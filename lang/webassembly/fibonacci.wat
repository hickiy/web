(module
  ;; 导入wasi的fd_write函数用于打印
  (import "wasi_snapshot_preview1" "fd_write"
    (func $fd_write (param i32 i32 i32 i32) (result i32))
  )

  ;; 迭代计算斐波那契数
  (func $fib (param $n i32) (result i64)
    (local $a i64) (local $b i64) (local $tmp i64)
    (local.set $a (i64.const 0))
    (local.set $b (i64.const 1))
    (block $end
      (loop $loop
        (br_if $end (i32.eqz (local.get $n)))
        (local.set $tmp (local.get $b))
        (local.set $b (i64.add (local.get $a) (local.get $b)))
        (local.set $a (local.get $tmp))
        (local.set $n (i32.sub (local.get $n) (i32.const 1)))
        (br $loop)
      )
    )
    (local.get $a)
  )

  ;; 内存声明
  (memory 1)
  (export "memory" (memory 0))

  ;; 将无符号整数写成十进制文本，返回写入的字节数
  (func $write_u64 (param $value i64) (param $ptr i32) (result i32)
    (local $tmp i64)
    (local $len i32)
    (local $digit i32)
    (local $i i32)
    (local $swap i32)
    (local.set $tmp (local.get $value))
    (local.set $len (i32.const 0))
    (block $convert_done
      (loop $convert
        (br_if $convert_done (i64.eqz (local.get $tmp)))
        (local.set $digit (i32.wrap_i64 (i64.rem_u (local.get $tmp) (i64.const 10))))
        (i32.store8
          (i32.add (local.get $ptr) (local.get $len))
          (i32.add (local.get $digit) (i32.const 48))
        )
        (local.set $tmp (i64.div_u (local.get $tmp) (i64.const 10)))
        (local.set $len (i32.add (local.get $len) (i32.const 1)))
        (br $convert)
      )
    )
    (if (i32.eqz (local.get $len))
      (then
        (i32.store8 (local.get $ptr) (i32.const 48))
        (local.set $len (i32.const 1))
      )
    )
    (local.set $i (i32.const 0))
    (block $reverse_done
      (loop $reverse
        (br_if $reverse_done (i32.ge_u (local.get $i) (i32.div_u (local.get $len) (i32.const 2))))
        (local.set $swap
          (i32.load8_u (i32.add (local.get $ptr) (local.get $i)))
        )
        (i32.store8
          (i32.add (local.get $ptr) (local.get $i))
          (i32.load8_u (i32.add (local.get $ptr) (i32.sub (local.get $len) (i32.add (local.get $i) (i32.const 1)))))
        )
        (i32.store8
          (i32.add (local.get $ptr) (i32.sub (local.get $len) (i32.add (local.get $i) (i32.const 1))))
          (local.get $swap)
        )
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $reverse)
      )
    )
    (local.get $len)
  )

  ;; 用于存储输出字符串的缓冲区
  (data (i32.const 1024) "Fibonacci(")

  ;; 主函数
  (func $main (export "_start")
    (local $len i32)
    (local $start i32)
    (local $prefix_len i32)
    (local $n i32)
    (local $result i64)
    (local.set $n (i32.const 40))
    (local.set $result (call $fib (local.get $n)))

    ;; 写入动态参数和分隔符 ") = "
    (local.set $len
      (call $write_u64
        (i64.extend_i32_u (local.get $n))
        (i32.add (i32.const 1024) (i32.const 10))
      )
    )
    (i32.store8 (i32.add (i32.const 1034) (local.get $len)) (i32.const 41)) ;; ')'
    (i32.store8 (i32.add (i32.const 1035) (local.get $len)) (i32.const 32)) ;; ' '
    (i32.store8 (i32.add (i32.const 1036) (local.get $len)) (i32.const 61)) ;; '='
    (i32.store8 (i32.add (i32.const 1037) (local.get $len)) (i32.const 32)) ;; ' '
    (local.set $prefix_len (i32.add (i32.const 14) (local.get $len)))

    ;; 将斐波那契结果追加到前缀后
    (local.set $start (i32.add (i32.const 1024) (local.get $prefix_len)))
    (local.set $len (call $write_u64 (local.get $result) (local.get $start)))

    ;; 添加换行符
    (i32.store8 (i32.add (local.get $start) (local.get $len)) (i32.const 10)) ;; '\n'

    ;; iov结构体
    (i32.store (i32.const 1000) (i32.const 1024)) ;; buf ptr

    ;; 更新 iov 长度（前缀长度 + 结果位数 + 1换行）
    (i32.store (i32.const 1004) (i32.add (local.get $prefix_len) (i32.add (local.get $len) (i32.const 1)))) ;; buf len

    (call $fd_write
      (i32.const 1)      ;; fd 1 = stdout
      (i32.const 1000)   ;; iovs
      (i32.const 1)      ;; iovs_len
      (i32.const 0)      ;; nwritten
    )
    drop
  )
)