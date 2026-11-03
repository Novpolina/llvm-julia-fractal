; ModuleID = 'julia.irgen'
source_filename = "app.c"

declare void @simPutPixel(i32, i32, i32)

declare void @simFlush()

define void @app() {
bb0:
  br label %bb2

bb2:                                              ; preds = %bb124, %bb0
  %0 = phi i32 [ 0, %bb0 ], [ %100, %bb124 ]
  %1 = srem i32 %0, 600
  %2 = icmp slt i32 %1, 0
  %3 = select i1 %2, i32 600, i32 0
  %4 = add i32 %3, %1
  %5 = icmp slt i32 %4, 300
  %6 = sub i32 600, %4
  %7 = select i1 %5, i32 %4, i32 %6
  %8 = mul i32 %7, 880
  %9 = sdiv i32 %8, 600
  %10 = add i32 %9, -3430
  %11 = add i32 %0, 170
  %12 = srem i32 %11, 840
  %13 = icmp slt i32 %12, 0
  %14 = select i1 %13, i32 840, i32 0
  %15 = add i32 %14, %12
  %16 = icmp slt i32 %15, 420
  %17 = sub i32 840, %15
  %18 = select i1 %16, i32 %15, i32 %17
  %19 = mul i32 %18, 1040
  %20 = sdiv i32 %19, 840
  %21 = add i32 %20, 380
  %22 = sdiv i32 %0, 3
  br label %bb27

bb27:                                             ; preds = %bb120, %bb2
  %23 = phi i32 [ 0, %bb2 ], [ %96, %bb120 ]
  %24 = mul i32 %23, 7372
  %25 = udiv i32 %24, 191
  %26 = add i32 %25, -3686
  %27 = shl i32 %23, 2
  %28 = or i32 %27, 1
  %29 = or i32 %27, 2
  br label %bb36

bb36:                                             ; preds = %bb108, %bb27
  %30 = phi i32 [ 0, %bb27 ], [ %94, %bb108 ]
  %31 = mul i32 %30, 14746
  %32 = udiv i32 %31, 383
  %33 = add i32 %32, -7373
  br label %bb42

bb42:                                             ; preds = %bb59, %bb36
  %34 = phi i32 [ %33, %bb36 ], [ %49, %bb59 ]
  %35 = phi i32 [ %26, %bb36 ], [ %53, %bb59 ]
  %36 = phi i32 [ 0, %bb36 ], [ %54, %bb59 ]
  %37 = add i32 %34, -8193
  %38 = icmp ult i32 %37, -16385
  %39 = icmp sgt i32 %35, 8192
  %40 = select i1 %38, i1 true, i1 %39
  %41 = icmp slt i32 %35, -8192
  %42 = select i1 %40, i1 true, i1 %41
  br i1 %42, label %bb70, label %bb53

bb53:                                             ; preds = %bb42
  %43 = mul i32 %34, %34
  %44 = mul i32 %35, %35
  %45 = add i32 %44, %43
  %46 = icmp ugt i32 %45, 67108864
  br i1 %46, label %bb70, label %bb59

bb59:                                             ; preds = %bb53
  %47 = sub i32 %43, %44
  %48 = sdiv i32 %47, 4096
  %49 = add i32 %10, %48
  %50 = shl i32 %34, 1
  %51 = mul i32 %50, %35
  %52 = sdiv i32 %51, 4096
  %53 = add i32 %21, %52
  %54 = add i32 %36, 1
  %55 = icmp eq i32 %54, 48
  br i1 %55, label %bb108, label %bb42

bb70:                                             ; preds = %bb53, %bb42
  %56 = icmp eq i32 %36, 48
  br i1 %56, label %bb108, label %bb73

bb73:                                             ; preds = %bb70
  %57 = mul i32 %36, 9
  %58 = add i32 %57, %22
  %59 = and i32 %58, 255
  %60 = mul i32 %36, 207
  %61 = udiv i32 %60, 48
  %62 = add i32 %61, 48
  %63 = icmp ult i32 %59, 128
  %64 = shl i32 %59, 1
  %65 = xor i32 %64, 510
  %66 = select i1 %63, i32 %64, i32 %65
  %67 = mul i32 %66, %62
  %68 = udiv i32 %67, 255
  %69 = add i32 %58, 85
  %70 = and i32 %69, 255
  %71 = icmp ult i32 %70, 128
  %72 = shl i32 %70, 1
  %73 = xor i32 %72, 510
  %74 = select i1 %71, i32 %72, i32 %73
  %75 = mul i32 %74, %62
  %76 = udiv i32 %75, 255
  %77 = add i32 %58, 170
  %78 = and i32 %77, 255
  %79 = icmp ult i32 %78, 128
  %80 = shl i32 %78, 1
  %81 = xor i32 %80, 510
  %82 = select i1 %79, i32 %80, i32 %81
  %83 = mul i32 %82, %62
  %84 = udiv i32 %83, 255
  %85 = shl i32 %68, 16
  %86 = shl i32 %76, 8
  %87 = or i32 %84, %85
  %88 = or i32 %87, %86
  %89 = or i32 %88, -16777216
  br label %bb108

bb108:                                            ; preds = %bb73, %bb70, %bb59
  %90 = phi i32 [ %89, %bb73 ], [ -16580600, %bb70 ], [ -16580600, %bb59 ]
  %91 = shl i32 %30, 2
  %92 = or i32 %91, 1
  call void @simPutPixel(i32 %92, i32 %28, i32 %90)
  %93 = or i32 %91, 2
  call void @simPutPixel(i32 %93, i32 %28, i32 %90)
  call void @simPutPixel(i32 %92, i32 %29, i32 %90)
  call void @simPutPixel(i32 %93, i32 %29, i32 %90)
  %94 = add i32 %30, 1
  %95 = icmp eq i32 %94, 384
  br i1 %95, label %bb120, label %bb36

bb120:                                            ; preds = %bb108
  %96 = add i32 %23, 1
  %97 = icmp eq i32 %96, 192
  br i1 %97, label %bb124, label %bb27

bb124:                                            ; preds = %bb120
  call void @simFlush()
  %98 = add i32 %0, 1
  %99 = icmp eq i32 %98, 1000000
  %100 = select i1 %99, i32 0, i32 %98
  br label %bb2
}
