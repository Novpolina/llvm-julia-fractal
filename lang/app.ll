; ModuleID = 'J32'
source_filename = "lang/app.j32"

define internal i32 @j32.triangle(i32 %0, i32 %1, i32 %2) {
entry:
  %3 = icmp ne i32 %1, 0
  %4 = select i1 %3, i32 %1, i32 1
  %5 = sext i32 %0 to i64
  %6 = sext i32 %4 to i64
  %7 = srem i64 %5, %6
  %8 = trunc i64 %7 to i32
  %9 = select i1 %3, i32 %8, i32 0
  %10 = icmp slt i32 %9, 0
  %11 = zext i1 %10 to i32
  %12 = icmp ne i32 %11, 0
  br i1 %12, label %if.then, label %if.else

if.then:                                          ; preds = %entry
  %13 = add i32 %9, %1
  br label %if.end

if.else:                                          ; preds = %entry
  br label %if.end

if.end:                                           ; preds = %if.else, %if.then
  %t.0 = phi i32 [ %13, %if.then ], [ %9, %if.else ]
  %14 = sext i32 %1 to i64
  %15 = sdiv i64 %14, 2
  %16 = trunc i64 %15 to i32
  %17 = select i1 true, i32 %16, i32 0
  %18 = icmp sge i32 %t.0, %17
  %19 = zext i1 %18 to i32
  %20 = icmp ne i32 %19, 0
  br i1 %20, label %if.then1, label %if.else2

if.then1:                                         ; preds = %if.end
  %21 = sub i32 %1, %t.0
  br label %if.end3

if.else2:                                         ; preds = %if.end
  br label %if.end3

if.end3:                                          ; preds = %if.else2, %if.then1
  %t.1 = phi i32 [ %21, %if.then1 ], [ %t.0, %if.else2 ]
  %22 = mul i32 %t.1, 4
  %23 = mul i32 %22, %2
  %24 = icmp ne i32 %1, 0
  %25 = select i1 %24, i32 %1, i32 1
  %26 = sext i32 %23 to i64
  %27 = sext i32 %25 to i64
  %28 = sdiv i64 %26, %27
  %29 = trunc i64 %28 to i32
  %30 = select i1 %24, i32 %29, i32 0
  %31 = sub i32 %30, %2
  ret i32 %31
}

define internal i32 @j32.iterations(i32 %0, i32 %1, i32 %2, i32 %3) {
entry:
  br label %loop.test

loop.test:                                        ; preds = %if.end7, %entry
  %n.0 = phi i32 [ 0, %entry ], [ %47, %if.end7 ]
  %im.0 = phi i32 [ %1, %entry ], [ %46, %if.end7 ]
  %re.0 = phi i32 [ %0, %entry ], [ %39, %if.end7 ]
  %4 = icmp slt i32 %n.0, 48
  %5 = zext i1 %4 to i32
  %6 = icmp ne i32 %5, 0
  br i1 %6, label %loop.body, label %loop.end

loop.body:                                        ; preds = %loop.test
  %7 = icmp sgt i32 %re.0, 8192
  %8 = zext i1 %7 to i32
  %9 = icmp ne i32 %8, 0
  br i1 %9, label %logic.end, label %logic.rhs

loop.end:                                         ; preds = %if.then5, %if.then, %loop.test
  ret i32 %n.0

if.then:                                          ; preds = %logic.end4
  br label %loop.end

if.else:                                          ; preds = %logic.end4
  br label %if.end

if.end:                                           ; preds = %if.else
  %10 = mul i32 %re.0, %re.0
  %11 = mul i32 %im.0, %im.0
  %12 = add i32 %10, %11
  %13 = icmp sgt i32 %12, 67108864
  %14 = zext i1 %13 to i32
  %15 = icmp ne i32 %14, 0
  br i1 %15, label %if.then5, label %if.else6

logic.rhs:                                        ; preds = %loop.body
  %16 = icmp slt i32 %re.0, -8192
  %17 = zext i1 %16 to i32
  %18 = icmp ne i32 %17, 0
  %19 = zext i1 %18 to i32
  br label %logic.end

logic.end:                                        ; preds = %logic.rhs, %loop.body
  %20 = phi i32 [ 1, %loop.body ], [ %19, %logic.rhs ]
  %21 = icmp ne i32 %20, 0
  br i1 %21, label %logic.end2, label %logic.rhs1

logic.rhs1:                                       ; preds = %logic.end
  %22 = icmp sgt i32 %im.0, 8192
  %23 = zext i1 %22 to i32
  %24 = icmp ne i32 %23, 0
  %25 = zext i1 %24 to i32
  br label %logic.end2

logic.end2:                                       ; preds = %logic.rhs1, %logic.end
  %26 = phi i32 [ 1, %logic.end ], [ %25, %logic.rhs1 ]
  %27 = icmp ne i32 %26, 0
  br i1 %27, label %logic.end4, label %logic.rhs3

logic.rhs3:                                       ; preds = %logic.end2
  %28 = icmp slt i32 %im.0, -8192
  %29 = zext i1 %28 to i32
  %30 = icmp ne i32 %29, 0
  %31 = zext i1 %30 to i32
  br label %logic.end4

logic.end4:                                       ; preds = %logic.rhs3, %logic.end2
  %32 = phi i32 [ 1, %logic.end2 ], [ %31, %logic.rhs3 ]
  %33 = icmp ne i32 %32, 0
  br i1 %33, label %if.then, label %if.else

if.then5:                                         ; preds = %if.end
  br label %loop.end

if.else6:                                         ; preds = %if.end
  br label %if.end7

if.end7:                                          ; preds = %if.else6
  %34 = sub i32 %10, %11
  %35 = sext i32 %34 to i64
  %36 = sdiv i64 %35, 4096
  %37 = trunc i64 %36 to i32
  %38 = select i1 true, i32 %37, i32 0
  %39 = add i32 %38, %2
  %40 = mul i32 2, %re.0
  %41 = mul i32 %40, %im.0
  %42 = sext i32 %41 to i64
  %43 = sdiv i64 %42, 4096
  %44 = trunc i64 %43 to i32
  %45 = select i1 true, i32 %44, i32 0
  %46 = add i32 %45, %3
  %47 = add i32 %n.0, 1
  br label %loop.test
}

define internal i32 @j32.wave(i32 %0) {
entry:
  %1 = and i32 %0, 255
  %2 = icmp sge i32 %1, 128
  %3 = zext i1 %2 to i32
  %4 = icmp ne i32 %3, 0
  br i1 %4, label %if.then, label %if.else

if.then:                                          ; preds = %entry
  %5 = sub i32 255, %1
  br label %if.end

if.else:                                          ; preds = %entry
  br label %if.end

if.end:                                           ; preds = %if.else, %if.then
  %t.0 = phi i32 [ %5, %if.then ], [ %1, %if.else ]
  %6 = mul i32 %t.0, 2
  ret i32 %6
}

define internal i32 @j32.color(i32 %0, i32 %1) {
entry:
  %2 = icmp ne i32 %0, 48
  %3 = zext i1 %2 to i32
  %4 = icmp ne i32 %3, 0
  br i1 %4, label %if.then, label %if.else

if.then:                                          ; preds = %entry
  %5 = mul i32 %0, 9
  %6 = add i32 %5, %1
  %7 = and i32 %6, 255
  %8 = mul i32 %0, 207
  %9 = udiv i32 %8, 48
  %10 = select i1 true, i32 %9, i32 0
  %11 = add i32 48, %10
  %12 = call i32 @j32.wave(i32 %7)
  %13 = mul i32 %12, %11
  %14 = udiv i32 %13, 255
  %15 = select i1 true, i32 %14, i32 0
  %16 = add i32 %7, 85
  %17 = call i32 @j32.wave(i32 %16)
  %18 = mul i32 %17, %11
  %19 = udiv i32 %18, 255
  %20 = select i1 true, i32 %19, i32 0
  %21 = add i32 %7, 170
  %22 = call i32 @j32.wave(i32 %21)
  %23 = mul i32 %22, %11
  %24 = udiv i32 %23, 255
  %25 = select i1 true, i32 %24, i32 0
  %26 = shl i32 %15, 16
  %27 = or i32 -16777216, %26
  %28 = shl i32 %20, 8
  %29 = or i32 %27, %28
  %30 = or i32 %29, %25
  br label %if.end

if.else:                                          ; preds = %entry
  br label %if.end

if.end:                                           ; preds = %if.else, %if.then
  %argb.0 = phi i32 [ %30, %if.then ], [ -16580600, %if.else ]
  ret i32 %argb.0
}

define void @app() {
entry:
  br label %loop.test

loop.test:                                        ; preds = %if.end, %entry
  %frame.0 = phi i32 [ 0, %entry ], [ %frame.1, %if.end ]
  br i1 true, label %loop.body, label %loop.end

loop.body:                                        ; preds = %loop.test
  %0 = call i32 @j32.triangle(i32 %frame.0, i32 600, i32 220)
  %1 = add i32 -3210, %0
  %2 = add i32 %frame.0, 170
  %3 = call i32 @j32.triangle(i32 %2, i32 840, i32 260)
  %4 = add i32 640, %3
  br label %loop.test1

loop.end:                                         ; preds = %loop.test
  ret void

loop.test1:                                       ; preds = %loop.end6, %loop.body
  %gy.0 = phi i32 [ 0, %loop.body ], [ %29, %loop.end6 ]
  %5 = icmp slt i32 %gy.0, 192
  br i1 %5, label %loop.body2, label %loop.end3

loop.body2:                                       ; preds = %loop.test1
  %6 = mul i32 %gy.0, 7372
  %7 = udiv i32 %6, 191
  %8 = select i1 true, i32 %7, i32 0
  %9 = add i32 -3686, %8
  br label %loop.test4

loop.end3:                                        ; preds = %loop.test1
  call void @simFlush()
  %10 = add i32 %frame.0, 1
  %11 = icmp eq i32 %10, 1000000
  %12 = zext i1 %11 to i32
  %13 = icmp ne i32 %12, 0
  br i1 %13, label %if.then, label %if.else

loop.test4:                                       ; preds = %loop.end9, %loop.body2
  %gx.0 = phi i32 [ 0, %loop.body2 ], [ %31, %loop.end9 ]
  %14 = icmp slt i32 %gx.0, 384
  br i1 %14, label %loop.body5, label %loop.end6

loop.body5:                                       ; preds = %loop.test4
  %15 = mul i32 %gx.0, 14746
  %16 = udiv i32 %15, 383
  %17 = select i1 true, i32 %16, i32 0
  %18 = add i32 -7373, %17
  %19 = call i32 @j32.iterations(i32 %18, i32 %9, i32 %1, i32 %4)
  %20 = sext i32 %frame.0 to i64
  %21 = sdiv i64 %20, 3
  %22 = trunc i64 %21 to i32
  %23 = select i1 true, i32 %22, i32 0
  %24 = call i32 @j32.color(i32 %19, i32 %23)
  %25 = mul i32 %gx.0, 4
  %26 = add i32 %25, 1
  %27 = mul i32 %gy.0, 4
  %28 = add i32 %27, 1
  br label %loop.test7

loop.end6:                                        ; preds = %loop.test4
  %29 = add i32 %gy.0, 1
  br label %loop.test1

loop.test7:                                       ; preds = %loop.end12, %loop.body5
  %dy.0 = phi i32 [ 0, %loop.body5 ], [ %36, %loop.end12 ]
  %30 = icmp slt i32 %dy.0, 2
  br i1 %30, label %loop.body8, label %loop.end9

loop.body8:                                       ; preds = %loop.test7
  br label %loop.test10

loop.end9:                                        ; preds = %loop.test7
  %31 = add i32 %gx.0, 1
  br label %loop.test4

loop.test10:                                      ; preds = %loop.body11, %loop.body8
  %dx.0 = phi i32 [ 0, %loop.body8 ], [ %35, %loop.body11 ]
  %32 = icmp slt i32 %dx.0, 2
  br i1 %32, label %loop.body11, label %loop.end12

loop.body11:                                      ; preds = %loop.test10
  %33 = add i32 %26, %dx.0
  %34 = add i32 %28, %dy.0
  call void @simPutPixel(i32 %33, i32 %34, i32 %24)
  %35 = add i32 %dx.0, 1
  br label %loop.test10

loop.end12:                                       ; preds = %loop.test10
  %36 = add i32 %dy.0, 1
  br label %loop.test7

if.then:                                          ; preds = %loop.end3
  br label %if.end

if.else:                                          ; preds = %loop.end3
  br label %if.end

if.end:                                           ; preds = %if.else, %if.then
  %frame.1 = phi i32 [ 0, %if.then ], [ %10, %if.else ]
  br label %loop.test
}

declare void @simPutPixel(i32, i32, i32)

declare void @simFlush()
