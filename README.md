# Динамический фрактал Жюлиа на LLVM

Учебный проект для курса по LLVM: генерация кадров динамического множества
Жюлиа с выводом через минимальный интерфейс `sim.h`.
Новикова Полина, Б01-307 (Yadro), МФТИ


## Идея

Для каждой точки комплексной плоскости многократно вычисляется

```text
z(n + 1) = z(n)^2 + c.
```

Число итераций до выхода за окружность радиуса 2 задаёт цвет точки. Параметр
`c` и палитра медленно изменяются, поэтому геометрия и цвет фрактала
анимируются.

## Зависимости

Для Ubuntu или WSL:

```bash
sudo apt update
sudo apt install clang llvm make libsdl2-dev
```

## Сборка и запуск

```bash
make
./julia
```

## Проверка без графического окна

```bash
make test
```

Тест вычисляет два полных кадра, проверяет координаты каждого пикселя и число
операций рисования.

Сохранить первый кадр без открытия SDL-окна можно так:

```bash
make preview
```

Команда создаст переносимое изображение `preview.ppm`.

## Генерация LLVM IR

```bash
make ir
```

Будут созданы:

- `app_O2.ll` — оптимизация `-O2`;
- `app_Os.ll` — оптимизация `-Os`.


## Структура

```text
app.c                 вычисление и отрисовка кадра
app_O2.ll             оптимизированный LLVM IR логического модуля
app_Os.ll             компактный вариант LLVM IR
sim.h                 графический интерфейс
sim.c                 реализация интерфейса через SDL2
start.c               запуск приложения
tests/headless_sim.c  smoke-тест без SDL
tests/frame_dump.c    сохранение первого кадра без SDL
Makefile               команды сборки и генерации IR
```

## Задание №2: динамическая трасса LLVM Pass

Продолжение задания №1 на том же `app.c`: инструментирование уже
оптимизированного IR на `-O2` и `-Os`, рантайм-трасса `User <- Operand`
и анализ скользящих окон длиной 1–5. Задание со звёздочкой:
User `phi` пропускается, операнд `phi` рекурсивно раскрывается во все
входящие инструкции, с защитой от циклов.

Проверено на LLVM 18.1.3:

```bash
sudo apt install clang-18 llvm-18-dev libsdl2-dev zlib1g-dev make python3
make trace-test LLVM_CONFIG=llvm-config-18
make trace LLVM_CONFIG=llvm-config-18 TRACE_FRAMES=2
make trace-analysis LLVM_CONFIG=llvm-config-18
```

`make trace` запускает приложение через SDL2 и штатный `sim.c`, собирает
два полных кадра, сохраняет трассы и контрольные суммы. Для запуска без
дисплея предусмотрен `make trace-headless`. Pass обрабатывает только
модуль `app.c`; графическая библиотека и логгер не инструментируются.

Результаты и интерпретация: [statistics/README.md](statistics/README.md).
Полные трассы сжаты gzip без потерь; текстовые примеры лежат рядом.
Вывести записи в исходном порядке:

```bash
python3 tools/decode_trace.py statistics/O2 --limit 40
python3 tools/decode_trace.py statistics/Os --kind instructions --limit 40
# Без --limit выводится вся трасса.
```

Код: [pass/UseTracePass.cpp](pass/UseTracePass.cpp),
[pass/trace_runtime.c](pass/trace_runtime.c).
Тесты проверяют рантайм-ветвление, раскрытие вложенных/циклических phi,
повторные операнды, фильтр app.c, повторное применение Pass, частоты окон
и совпадение результатов с неинструментированной сборкой.

## Задание №3: IR-генератор и интерпретация

Добавлен [генератор логического модуля](irgen/app_ir_gen.cpp), который
строит IR вызовами `IRBuilder`. [ExecutionEngine](irgen/run.cpp) исполняет
его через LLVM Interpreter или MCJIT с пробросом графических функций.
Генерируется только вызываемая `app`: вычислительные функции встроены в неё
при `-O2`. Подробности и воспроизведение — [irgen/README.md](irgen/README.md).

```bash
make irgen LLVM_CONFIG=llvm-config-18
make irgen-run LLVM_CONFIG=llvm-config-18 TRACE_FRAMES=2
make irgen-test LLVM_CONFIG=llvm-config-18
```

## Задание №4: собственная ISA и ASM2IR

[Julia32](asm/ISA.md) — набор инструкций на основе статистики задания №2
и IR фрактала. [Приложение на ASM](asm/app.s) исполняется тремя способами:
симуляция, ASM2IR с эмулирующими функциями, ASM2IR с IR-эквивалентами.
Оба варианта ASM2IR запускаются на ExecutionEngine (MCJIT).
Описание, тесты и команды — [asm/README.md](asm/README.md).

```bash
make asm LLVM_CONFIG=llvm-config-18
TRACE_FRAMES=4 build/asm/asm-run asm/app.s full
make asm-test LLVM_CONFIG=llvm-config-18
```

## Задание №5. Фронтенд языка J32

[Фрактал на J32](lang/app.j32) переводится в LLVM IR фронтендом на
Flex и Bison. ExecutionEngine исполняет программу через LLVM Interpreter
или MCJIT и подключает графические функции SDL2.
[Грамматика, примеры и проверки](lang/README.md).

```bash
make lang LLVM_CONFIG=llvm-config-18
TRACE_FRAMES=4 build/lang/j32 lang/app.j32 --engine=interpreter
make lang-test LLVM_CONFIG=llvm-config-18
```
