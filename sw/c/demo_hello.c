// EXPECT_UART: Hello from C on RV32I
#define UART_TX     (*(volatile unsigned *)0x20000000)
#define UART_STATUS (*(volatile unsigned *)0x20000004)

static void putc_(char c) {
  while (!(UART_STATUS & 1)) {}
  UART_TX = (unsigned char)c;
}

int main(void) {
  const char *s = "Hello from C on RV32I\n";
  while (*s) putc_(*s++);
  return 0;
}
