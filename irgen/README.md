# Задание №3: генератор LLVM IR и ExecutionEngine

Продолжение фрактала Жюлиа из задания №1 и анализа трасс из задания №2.
`app_ir_gen.cpp` создаёт логический модуль через LLVM C++ API: функции,
базовые блоки, арифметические инструкции, сравнения, переходы и phi.
Вызовы `addIncoming` связывают phi после создания всех инструкций.

## Состав генерируемого модуля

Исходный `app.c` компилируется с `-O2 -fno-vectorize -fno-slp-vectorize`.
При LLVM 18 вычислительные функции `triangleWave`, `calculateIterations`,
`makeColor`, `colorWave`, `drawCell` встроены в `app`. Их отдельно оставшиеся
определения из исходного IR во время этого запуска не вызываются.
Генератор создаёт только определение `void app()` и два внешних объявления:

```llvm
declare void @simPutPixel(i32, i32, i32)
declare void @simFlush()
```

Вся вычислительная логика находится внутри генерируемой `app`.
`simInit`, SDL2, контроль кадров и `main` остаются в нативной части.
Модуль не содержит логгера задания №2.

## Сборка и запуск

Проверено на Ubuntu/WSL с LLVM 18.1.3. Все инструменты LLVM должны быть
одной версии:

```bash
sudo apt install clang-18 llvm-18-dev libsdl2-dev make python3
make irgen LLVM_CONFIG=llvm-config-18
make irgen-run LLVM_CONFIG=llvm-config-18 TRACE_FRAMES=2
```

`irgen-run` создаёт IR в памяти, выполняет `verifyModule`, создаёт
`ExecutionEngine` с `EngineKind::Interpreter` и вызывает
`runFunction(app, {})`. Это настоящий LLVM Interpreter.

Графические функции пробрасываются через адаптеры `lle_X_simPutPixel`
и `lle_X_simFlush`, зарегистрированные с `DynamicLibrary::AddSymbol`.
Они преобразуют `GenericValue` в аргументы нативных функций. Такой вариант
не требует libffi. Альтернативный режим MCJIT использует
`InstallLazyFunctionCreator`, как пример преподавателя:

```bash
TRACE_FRAMES=2 build/irgen/app-ir-gen --engine=jit
TRACE_FRAMES=2 build/irgen/app-ir-gen-headless --engine=interpreter
build/irgen/app-ir-gen-headless --emit build/irgen/app.generated.ll
```

SDL-режим вызывает функции существующего `sim.c`. Для ограничения запуска
повторно используется `tests/trace_driver.c`: после заданного количества
полных кадров программа завершает процесс через `exit(0)`. По умолчанию
рисуются два кадра; `TRACE_FRAMES` принимает значения 1–1000000.
Лимит находится в нативном драйвере; цикл `app` остаётся исходным бесконечным.
Каждый кадр сопровождается числом пикселей и контрольной суммой координат
и цветов. Headless-режим выполняет ту же логику без открытия окна.

## Как получен C++-генератор

В задании допускается написать либо сгенерировать генератор. Здесь выбран
второй вариант. `emit_builder.cpp` — вспомогательная программа, читающая
оптимизированный IR **на этапе подготовки C++-исходника** и выводящая
вызовы `IRBuilder`. Она обрабатывает только `app` и явно отклоняет
неподдерживаемые инструкции и вызовы невстроенных функций.

```bash
make irgen-regenerate LLVM_CONFIG=llvm-config-18
make irgen LLVM_CONFIG=llvm-config-18
```

Результат — сохранённый `irgen/app_ir_gen.cpp`. Обычная сборка использует
этот исходник. При запуске генератор не читает `.ll`/`.bc`, не запускает
Clang и не линкуется с вычислительной реализацией из `app.c`.
Объявленная в `run.cpp` нативная `app()` служит только мостом из драйвера
к `ExecutionEngine::runFunction`.

При восстановлении IR сохраняются операции, типы, константы, порядок
инструкций, рёбра CFG и incoming-значения phi. Оптимизационные атрибуты,
метаданные и флаги `nsw`/`nuw` не переносятся; для воспроизведения
определённого поведения исходной программы они не нужны.

## Проверка

```bash
make irgen-test LLVM_CONFIG=llvm-config-18
```

Проверяется воспроизводимость C++-генератора, верификация модуля, состав
функций, независимая компиляция полученного IR и совпадение четырёх кадров
с исходным `app.c` во всех комбинациях Interpreter/MCJIT и SDL/headless.
Четвёртый кадр проверяет также изменение цветовой фазы `frame / 3`.
Результат последнего запуска — `build/irgen/validation.txt`.
Сохранённый протокол проверки — [validation.txt](validation.txt),
пример созданного модулем IR — [app.generated.ll](app.generated.ll).

## Материалы курса

- [Пример генератора приложения](https://github.com/lisitsynSA/llvm_course/blob/main/SDL/IRGen/app_ir_gen.cpp)
- [Примеры LLVM_IRGen](https://github.com/lisitsynSA/llvm_course/tree/main/LLVM_IRGen)
- [Внешние вызовы LLVM Interpreter](https://github.com/llvm/llvm-project/blob/llvmorg-18.1.3/llvm/lib/ExecutionEngine/Interpreter/ExternalFunctions.cpp)

ASM2IR, собственная ISA и разбор выражений из новых лекций относятся
к последующим этапам курса. Здесь реализовано задание №3: генерация IR
логического модуля и его исполнение с пробросом графических функций.
