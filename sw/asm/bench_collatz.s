  li s1, 0
  li s2, 1
  li s3, 60
outer:
  mv t0, s2
step:
  li t1, 1
  beq t0, t1, done
  andi t2, t0, 1
  beqz t2, even
  slli t3, t0, 1
  add t0, t0, t3
  addi t0, t0, 1
  j count
even:
  srli t0, t0, 1
count:
  addi s1, s1, 1
  j step
done:
  addi s2, s2, 1
  blt s2, s3, outer
  li t4, 5000
  bgt s1, t4, fail
  j pass
