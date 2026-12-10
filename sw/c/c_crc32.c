static unsigned crc32(const unsigned char *p, int n) {
  unsigned crc = 0xFFFFFFFFu;
  for (int i = 0; i < n; i++) {
    crc ^= p[i];
    for (int k = 0; k < 8; k++)
      crc = (crc >> 1) ^ (0xEDB88320u & (0u - (crc & 1u)));
  }
  return ~crc;
}

int main(void) {
  static const unsigned char msg[] = "123456789";
  return crc32(msg, 9) == 0xCBF43926u ? 0 : 1;
}
