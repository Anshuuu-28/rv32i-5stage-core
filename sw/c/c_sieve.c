#define N 300
static unsigned char composite[N + 1];

int main(void) {
  int count = 0;
  for (int i = 2; i <= N; i++) {
    if (!composite[i]) {
      count++;
      for (int j = i + i; j <= N; j += i) composite[j] = 1;
    }
  }
  return count == 62 ? 0 : 1;
}
