#define N 40
static unsigned data[N];

int main(void) {
  unsigned x = 12345;
  for (int i = 0; i < N; i++) {
    x = (x << 2) + x + 3;
    data[i] = x & 0x3FF;
  }
  for (int i = 0; i < N - 1; i++)
    for (int j = 0; j < N - 1 - i; j++)
      if (data[j] > data[j + 1]) {
        unsigned t = data[j];
        data[j] = data[j + 1];
        data[j + 1] = t;
      }
  for (int i = 1; i < N; i++)
    if (data[i - 1] > data[i]) return 1;
  return 0;
}
