"""
verify.py - Kiểm chứng ciphertext mà FPGA gửi về có đúng hay không.

Script dùng CÙNG thuật toán với FPGA để tự tính ciphertext rồi so sánh:
AES-128 chế độ CTR, khoá và IV theo ví dụ chuẩn NIST SP 800-38A F.5.1.

  1) Xem trước kết quả (không cần kit):
       python verify.py --demo HELLO

  2) Giải mã chuỗi hex copy từ Hercules (tính từ lúc vừa bấm RESET):
       python verify.py --decrypt "A4 C9 93 3F D7"

  3) Kiểm tra tự động với kit (gửi N byte ngẫu nhiên, so từng byte):
       python verify.py --port COM15 --count 1000

Cài thư viện:  pip install pyserial pycryptodome
"""

import argparse
import os
import time

from Crypto.Cipher import AES        # pip install pycryptodome

BAUD = 115200

# Phải giống các generic trong uart_crypto_top.vhd
AES_KEY = bytes.fromhex("2B7E151628AED2A6ABF7158809CF4F3C")
AES_IV = bytes.fromhex("F0F1F2F3F4F5F6F7F8F9FAFBFCFDFEFF")


class AesCtr:
    """Mô hình phần mềm của aes_ctr.vhd: khoá dòng = AES(K, IV), AES(K, IV+1), ..."""

    def __init__(self, key=AES_KEY, iv=AES_IV):
        self.aes = AES.new(key, AES.MODE_ECB)              # chỉ dùng hàm mã hoá 1 khối
        self.counter = int.from_bytes(iv, "big")
        self.block = b""                                   # các byte khoá chưa dùng

    def next_key(self):
        if not self.block:                                 # hết 16 byte -> tính khối mới
            self.block = self.aes.encrypt(self.counter.to_bytes(16, "big"))
            self.counter = (self.counter + 1) % (1 << 128)
        key, self.block = self.block[0], self.block[1:]
        return key


def xor_with_keystream(data, keystream):
    """Mã hoá hoặc giải mã (với XOR, hai việc này là một)."""
    return bytes(b ^ keystream.next_key() for b in data)


def to_hex(data):
    return " ".join(f"{b:02X}" for b in data)


# ---------------------------------------------------------------- Chế độ 1
def demo(text):
    plain = text.encode()
    cipher = xor_with_keystream(plain, AesCtr())
    back = xor_with_keystream(cipher, AesCtr())
    print(f"Plaintext : {text!r}  ->  {to_hex(plain)}")
    print(f"Ciphertext: {to_hex(cipher)}")
    print(f"Giải mã   : {back.decode(errors='replace')!r}")

    # Đối chiếu với AES-CTR chuẩn của thư viện pycryptodome
    ref = AES.new(AES_KEY, AES.MODE_CTR, nonce=b"", initial_value=AES_IV).encrypt(plain)
    print(f"Khớp với AES-CTR chuẩn của thư viện: {'CÓ' if ref == cipher else 'KHÔNG'}")


# ---------------------------------------------------------------- Chế độ 2
def decrypt(hex_text):
    cipher = bytes.fromhex(hex_text)
    plain = xor_with_keystream(cipher, AesCtr())
    print(f"Ciphertext: {to_hex(cipher)}")
    print(f"Plaintext : {plain.decode(errors='replace')!r}")


# ---------------------------------------------------------------- Chế độ 3
def hardware_test(port, count):
    import serial  # pip install pyserial

    input("Gạt SW0 lên (mã hoá), bấm nút RESET trên kit, rồi nhấn Enter...")

    keystream = AesCtr()
    errors = 0
    chunk = 16                      # gửi từng cụm 16 byte (bằng kích thước FIFO)
    start = time.time()

    with serial.Serial(port, BAUD, timeout=1) as ser:
        ser.reset_input_buffer()
        sent = 0
        while sent < count:
            n = min(chunk, count - sent)
            plain = os.urandom(n)
            ser.write(plain)
            received = ser.read(n)
            expected = xor_with_keystream(plain, keystream)

            if len(received) != n:
                print(f"Lỗi: chờ {n} byte nhưng chỉ nhận {len(received)} byte")
                return
            for i in range(n):
                if received[i] != expected[i]:
                    errors += 1
                    if errors <= 10:
                        print(f"  Sai byte #{sent + i}: gửi {plain[i]:02X}, "
                              f"nhận {received[i]:02X}, đúng ra {expected[i]:02X}")
            sent += n

    elapsed = time.time() - start
    print(f"Đã gửi {count} byte trong {elapsed:.2f} s ({count / elapsed:.0f} byte/s)")
    print(f"Số byte sai: {errors}  ->  {'ĐÚNG 100%' if errors == 0 else 'CÓ LỖI'}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description="Kiểm chứng mã hoá UART (AES-128 CTR) trên FPGA")
    ap.add_argument("--demo", metavar="TEXT", help="tính ciphertext mẫu cho TEXT")
    ap.add_argument("--decrypt", metavar="HEX", help="giải mã chuỗi hex từ Hercules")
    ap.add_argument("--port", help="cổng COM của kit, ví dụ COM15 hoặc /dev/ttyUSB1")
    ap.add_argument("--count", type=int, default=1000, help="số byte kiểm tra (mặc định 1000)")
    args = ap.parse_args()

    if args.demo:
        demo(args.demo)
    elif args.decrypt:
        decrypt(args.decrypt)
    elif args.port:
        hardware_test(args.port, args.count)
    else:
        ap.print_help()
