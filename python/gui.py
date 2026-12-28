"""
gui.py - Giao diện demo đề tài "Mã hoá UART real-time (PC gửi plaintext, nhận ciphertext)"

Chạy:   python gui.py
Cần:    pip install pyserial pycryptodome        (tkinter có sẵn trong Python)

Hai cách kết nối:
  * "KIT ẢO (giả lập)": không cần kit, máy tính tự giả lập FPGA (dùng khi viết báo cáo, tập demo).
  * Cổng COM của kit Arty A7 (ví dụ COM3): nói chuyện với FPGA thật qua UART 115200 8N1.

Mỗi byte gửi đi được ghi vào bảng cùng byte khoá, ciphertext nhận về, kết quả giải mã
và chữ ĐÚNG nếu ciphertext đúng với thuật toán của FPGA (AES-128 chế độ CTR,
khoá và IV theo ví dụ chuẩn NIST SP 800-38A).
"""

import queue
import threading
import tkinter as tk
from collections import deque
from tkinter import messagebox, ttk

import serial
import serial.tools.list_ports

from verify import BAUD, AesCtr

VIRTUAL_PORT = "KIT ẢO (giả lập)"
FONT_UI = "Segoe UI"        # font giao diện (có sẵn trên Windows, hỗ trợ tiếng Việt)
FONT_MONO = "Consolas"      # font chữ đều cho số hex


# =============================================================================
# Kit ảo: giả lập FPGA, có cùng cách dùng (write / read / close) như serial.Serial
# =============================================================================
class VirtualKit:
    def __init__(self, encrypt=True):
        self.encrypt = encrypt          # giống công tắc SW0
        self.reset()
        self._out = queue.Queue()       # byte "FPGA" gửi về PC

    def write(self, data):
        for b in data:
            if self.encrypt:
                self._out.put(b ^ self.aes.next_key())    # mã hoá giống FPGA
            else:
                self._out.put(b)                          # loopback

    def read(self, size=1):
        try:
            return bytes([self._out.get(timeout=0.1)])
        except queue.Empty:
            return b""

    def reset(self):                    # giống bấm nút RESET trên kit
        self.aes = AesCtr()

    def close(self):
        pass


# =============================================================================
# Cửa sổ chính
# =============================================================================
class App:
    def __init__(self, root):
        self.root = root
        self.port = None                # serial.Serial hoặc VirtualKit
        self.reader = None              # luồng đọc dữ liệu nền
        self.stop_event = threading.Event()
        self.rx_queue = queue.Queue()   # byte nhận được, chờ hiển thị
        self.pending = deque()          # plaintext đã gửi, đang chờ ciphertext trả về
        self.aes = AesCtr()             # mô hình khoá phía PC để kiểm tra
        self.count_sent = self.count_ok = self.count_err = 0

        root.title("Mã hoá UART real-time (AES-128 CTR) - Arty A7-35T")
        root.geometry("900x620")
        root.minsize(760, 500)
        root.protocol("WM_DELETE_WINDOW", self.on_close)

        self._build_ui()
        self.refresh_ports()
        self.root.after(20, self.process_rx)

    # ------------------------------------------------------------------ Giao diện
    def _build_ui(self):
        style = ttk.Style()
        style.configure(".", font=(FONT_UI, 10))
        style.configure("Treeview", font=(FONT_MONO, 11), rowheight=24)
        style.configure("Treeview.Heading", font=(FONT_UI, 10, "bold"))
        style.configure("Title.TLabel", font=(FONT_UI, 14, "bold"))

        pad = {"padx": 8, "pady": 4}

        ttk.Label(self.root, text="MÃ HOÁ UART REAL-TIME (AES-128 CTR): PC gửi plaintext, nhận ciphertext",
                  style="Title.TLabel").pack(anchor="w", padx=10, pady=(10, 2))

        # --- Kết nối
        f_conn = ttk.LabelFrame(self.root, text="Kết nối")
        f_conn.pack(fill="x", **pad)
        ttk.Label(f_conn, text="Cổng:").pack(side="left", padx=(8, 4), pady=6)
        self.cb_port = ttk.Combobox(f_conn, width=22, state="readonly")
        self.cb_port.pack(side="left", pady=6)
        ttk.Button(f_conn, text="Làm mới", command=self.refresh_ports).pack(side="left", padx=4)
        self.btn_connect = ttk.Button(f_conn, text="Kết nối", command=self.toggle_connect)
        self.btn_connect.pack(side="left", padx=4)
        self.lbl_status = ttk.Label(f_conn, text="Chưa kết nối", foreground="gray")
        self.lbl_status.pack(side="left", padx=10)

        # --- Điều khiển
        f_ctrl = ttk.LabelFrame(self.root, text="Điều khiển")
        f_ctrl.pack(fill="x", **pad)
        self.var_encrypt = tk.BooleanVar(value=True)
        ttk.Checkbutton(f_ctrl, text="Mã hoá (SW0 bật)", variable=self.var_encrypt,
                        command=self.on_mode_change).pack(side="left", padx=8, pady=6)
        ttk.Button(f_ctrl, text="Reset khoá (bấm cùng nút RESET trên kit)",
                   command=self.reset_key).pack(side="left", padx=4)
        ttk.Button(f_ctrl, text="Xoá bảng", command=self.clear_table).pack(side="left", padx=4)

        # --- Gửi dữ liệu
        f_send = ttk.LabelFrame(self.root, text="Plaintext gửi đi")
        f_send.pack(fill="x", **pad)
        self.entry = ttk.Entry(f_send, font=(FONT_MONO, 12))
        self.entry.pack(side="left", fill="x", expand=True, padx=8, pady=6)
        self.entry.bind("<Return>", lambda e: self.send_entry())
        self.entry.bind("<KeyPress>", self.on_key)
        ttk.Button(f_send, text="Gửi", command=self.send_entry).pack(side="left", padx=4)
        self.var_realtime = tk.BooleanVar(value=False)
        ttk.Checkbutton(f_send, text="Gửi ngay khi gõ", variable=self.var_realtime,
                        command=lambda: self.entry.delete(0, "end")).pack(side="left", padx=8)

        # --- Bảng kết quả
        f_table = ttk.LabelFrame(self.root, text="Kết quả (mỗi dòng là 1 byte)")
        f_table.pack(fill="both", expand=True, **pad)
        cols = ("stt", "char", "plain", "key", "cipher", "dec", "ok")
        heads = ("STT", "Ký tự", "Plaintext", "Khoá", "Ciphertext nhận", "Giải mã", "Kết quả")
        widths = (50, 70, 100, 80, 140, 90, 90)
        self.tree = ttk.Treeview(f_table, columns=cols, show="headings")
        for c, h, w in zip(cols, heads, widths):
            self.tree.heading(c, text=h)
            self.tree.column(c, width=w, anchor="center")
        self.tree.tag_configure("ok", foreground="#1a7f37")
        self.tree.tag_configure("err", foreground="#cf222e")
        sb = ttk.Scrollbar(f_table, orient="vertical", command=self.tree.yview)
        self.tree.configure(yscrollcommand=sb.set)
        self.tree.pack(side="left", fill="both", expand=True, padx=(8, 0), pady=6)
        sb.pack(side="left", fill="y", pady=6)

        # --- Chuỗi ciphertext + thống kê
        f_sum = ttk.Frame(self.root)
        f_sum.pack(fill="x", **pad)
        ttk.Label(f_sum, text="Ciphertext (hex):").pack(side="left", padx=(8, 4))
        self.var_cipher = tk.StringVar()
        ttk.Entry(f_sum, textvariable=self.var_cipher, font=(FONT_MONO, 11),
                  state="readonly").pack(side="left", fill="x", expand=True)
        self.lbl_stats = ttk.Label(self.root, text="")
        self.lbl_stats.pack(anchor="w", padx=16, pady=(0, 8))
        self.update_stats()

    # ------------------------------------------------------------------ Kết nối
    def refresh_ports(self):
        ports = [p.device for p in serial.tools.list_ports.comports()]
        self.cb_port["values"] = [VIRTUAL_PORT] + ports
        if not self.cb_port.get():
            self.cb_port.current(0)

    def toggle_connect(self):
        if self.port:
            self.disconnect()
        else:
            self.connect()

    def connect(self):
        name = self.cb_port.get()
        try:
            if name == VIRTUAL_PORT:
                self.port = VirtualKit(encrypt=self.var_encrypt.get())
            else:
                self.port = serial.Serial(name, BAUD, timeout=0.1)
        except serial.SerialException as e:
            messagebox.showerror("Lỗi kết nối", f"Không mở được {name}:\n{e}")
            self.port = None
            return

        self.stop_event.clear()
        self.reader = threading.Thread(target=self.read_loop, daemon=True)
        self.reader.start()
        self.reset_key(silent=True)
        self.btn_connect.config(text="Ngắt kết nối")
        self.lbl_status.config(text=f"Đã kết nối {name} ({BAUD} baud)", foreground="#1a7f37")
        if name != VIRTUAL_PORT:
            messagebox.showinfo("Nhắc nhở", "Bấm nút RESET trên kit để khoá hai bên bắt đầu giống nhau.")

    def disconnect(self):
        self.stop_event.set()
        if self.reader:
            self.reader.join(timeout=1)
        if self.port:
            self.port.close()
        self.port = None
        self.btn_connect.config(text="Kết nối")
        self.lbl_status.config(text="Chưa kết nối", foreground="gray")

    def read_loop(self):
        """Chạy ở luồng nền: đọc từng byte từ cổng, đẩy vào hàng đợi cho giao diện."""
        while not self.stop_event.is_set():
            try:
                data = self.port.read(1)
            except Exception:
                break
            for b in data:
                self.rx_queue.put(b)

    # ------------------------------------------------------------------ Gửi
    def send_bytes(self, data):
        if not self.port:
            messagebox.showwarning("Chưa kết nối", "Hãy chọn cổng và bấm Kết nối trước.")
            return
        for b in data:
            self.pending.append(b)
        self.port.write(data)
        self.count_sent += len(data)
        self.update_stats()

    def send_entry(self):
        if self.var_realtime.get():
            self.entry.delete(0, "end")          # chế độ gõ là gửi: Enter chỉ xoá ô nhập
            return
        text = self.entry.get()
        if text:
            self.send_bytes(text.encode("utf-8"))
            self.entry.delete(0, "end")

    def on_key(self, event):
        """Chế độ 'Gửi ngay khi gõ': mỗi phím bấm là 1 byte gửi đi lập tức."""
        if self.var_realtime.get() and event.char and event.char.isprintable():
            self.send_bytes(event.char.encode("utf-8"))

    # ------------------------------------------------------------------ Nhận và kiểm tra
    def process_rx(self):
        while not self.rx_queue.empty():
            self.show_byte(self.rx_queue.get())
        self.root.after(20, self.process_rx)

    def show_byte(self, cipher):
        plain = self.pending.popleft() if self.pending else None

        if self.var_encrypt.get():
            key = self.aes.next_key()            # khoá mà FPGA đã dùng cho byte này
            decrypted = cipher ^ key             # giải mã: XOR lại với cùng khoá
            key_text = f"{key:02X}"
        else:
            decrypted = cipher                   # loopback: không mã hoá
            key_text = "-"

        ok = plain is not None and decrypted == plain
        if ok:
            self.count_ok += 1
        else:
            self.count_err += 1

        n = self.count_ok + self.count_err
        item = self.tree.insert("", "end", tags=("ok" if ok else "err",), values=(
            n,
            show_char(plain),
            "--" if plain is None else f"{plain:02X}",
            key_text,
            f"{cipher:02X}",
            show_char(decrypted),
            "ĐÚNG" if ok else "SAI",
        ))
        self.tree.see(item)
        self.var_cipher.set((self.var_cipher.get() + f" {cipher:02X}").strip())
        self.update_stats()

    # ------------------------------------------------------------------ Điều khiển
    def on_mode_change(self):
        if isinstance(self.port, VirtualKit):
            self.port.encrypt = self.var_encrypt.get()   # kit ảo: gạt "SW0" theo

    def reset_key(self, silent=False):
        self.aes = AesCtr()
        self.pending.clear()
        if isinstance(self.port, VirtualKit):
            self.port.reset()                    # kit ảo: tự "bấm RESET"
        if not silent:
            self.lbl_status.config(text="Đã reset bộ đếm AES về giá trị ban đầu (IV)")

    def clear_table(self):
        self.tree.delete(*self.tree.get_children())
        self.var_cipher.set("")
        self.count_sent = self.count_ok = self.count_err = 0
        self.update_stats()

    def update_stats(self):
        self.lbl_stats.config(text=f"Đã gửi: {self.count_sent} byte    "
                                   f"Đúng: {self.count_ok}    Sai: {self.count_err}")

    def on_close(self):
        self.disconnect()
        self.root.destroy()


def show_char(b):
    """Hiển thị byte dạng ký tự nếu in được, ngược lại hiện dấu chấm."""
    if b is None:
        return "--"
    return f"'{chr(b)}'" if 32 <= b < 127 else "·"


if __name__ == "__main__":
    root = tk.Tk()
    App(root)
    root.mainloop()
