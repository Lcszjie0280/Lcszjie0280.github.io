---
title: "CS106L Lecture 9 — Function Templates"
aliases:
  - "CS106L L9 函数模板"
  - "CS106L Lecture 9"
course: "Stanford CS106L Fall 2026"
lecture: 9
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-09-FunctionTemplates.pdf"
tags:
  - cpp
  - CS106L
  - function-templates
  - generic-programming
  - template-argument-deduction
  - concepts
  - variadic-templates
  - overload-resolution
  - compile-time
  - cpp-practice
status: completed-and-reviewed
---

# CS106L Lecture 9 — Function Templates

> [!info] 课程信息
> - **来源：** [Stanford CS106L Fall 2026, Day 9 — Function Templates](https://web.stanford.edu/class/cs106l/lectures/2026Fall-09-FunctionTemplates.pdf)，**53 页**。
> - **核心主题：** Function Templates → Concepts → Variadic Templates → Bonus: Template Metaprogramming。
> - **我的学习进度：** 已完成 `findValue`、`myMin`（含混合类型和参数包递归）；已理解模板重载决议、Concepts 的目的和内嵌写法。
> - **标准：** 函数模板、`auto` 返回类型和递归可变参数模板的示例以 **C++17** 为主；`concept`、`requires`、`consteval` 是 **C++20**；`std::print`/`std::println` 属于 **C++23**。
> - **记录原则：** “讲义内容”和“自己实际写错过的代码/课后拓展”分开标示，避免回顾时混淆。

> [!abstract] 一句话总结
> **函数模板抽象“参数类型”；Concepts 把对类型能力的要求写进接口；可变参数模板抽象“参数个数”；模板元编程则利用编译期的类型与常量信息做更进一步的泛型计算。**

**前置：** [[CS106L_Lecture_06_Iterators_and_Pointers|Lecture 6：Iterators & Pointers]] · [[CS106L_Lecture_07_Classes_Inheritance_and_Virtuality|Lecture 7：Classes]] · [[CS106L_Lecture_08_Class_Templates_and_Const_Correctness|Lecture 8：Class Templates & Const Correctness]]

---

## 0. PDF 章节索引（按 PDF 页码）

| 页码 | 讲义内容 | 核心问题 |
|---|---|---|
| 1–5 | 模板回顾、教学安排 | 类模板与函数模板什么关系？ |
| 6–10 | `std::min` 的动机、通用模板语法 | 如何避免为 `int`/`double` 重复写同一算法？ |
| 11–15 | 函数模板实例化、显式指定类型和自动推导 | 编译器怎样知道 `T`？ |
| 16–17 | `std::min` 的两个陷阱：C 字符串、`long` 与 `int` | 为什么“能转换”不意味着“能推导”？ |
| 18–20 | 多类型参数、`auto`、`average` Activity | 返回类型与实际运算类型怎样确定？ |
| 21–29 | 泛型代码隐含的类型要求、迭代器 `find`、错误信息 | 为什么模板报错有时很长？ |
| 30–36 | Concepts、`requires`、`std::input_iterator` | 如何明确声明参数的类型约束？ |
| 37–47 | 可变参数模板、递归最小值、`std::print` | 怎样处理任意数量的参数？ |
| 48–53 | Bonus: TMP、`Factorial<N>`、`constexpr`/`consteval`、总结 | 为什么以及何时需要编译期计算？ |

---

# Part I — Function Templates（函数模板）

## 1. 为什么需要函数模板？（Slides 6–10）

普通函数重载可以复用相同名字，却仍需写多份近似的实现：

```cpp
int myMin(int a, int b) {
    return a < b ? a : b;
}

double myMin(double a, double b) {
    return a < b ? a : b;
}
```

**重复的不是算法，而只是类型。** 函数模板把类型变成参数：

```cpp
template <typename T>
T myMin(T a, T b) {
    return a < b ? a : b;
}
```

调用：

```cpp
auto x = myMin(3, 5);       // T = int，x 为 int
auto y = myMin(3.5, 2.5);   // T = double，y 为 double
```

- `template <typename T>`：声明类型模板参数 `T`；可以写 `template <class T>`。
- `T`：表示一个待确定的类型，并非动态类型。
- `myMin`：是**函数模板**；`myMin<int>` 可以表示一个特定模板特化。
- **模板仍是静态类型检查**：若实例化后的 `T` 不支持 `<`，模板函数体无法正常编译。

> [!important] 模板 ≠ 具体函数
> `template<typename T> T myMin(T,T)` 是一个函数模板；`myMin<int>(...)` 使用具体模板实参。讲义也称之为 template instantiation。实际编译器不必机械复制代码文本或每次都生成独立机器码。

### 1.1 类模板 vs. 函数模板（联系 L8）

| 类模板 | 函数模板 |
|---|---|
| `template<typename T> class Box { ... };` | `template<typename T> T square(T x) { ... }` |
| `Box<int> b{3};` | `square<int>(3);` |
| 常显式写模板实参（但 C++17 有 CTAD） | 通常能根据函数实参自动推导模板实参 |
| 生成具体类类型 | 实例化相应的函数特化 |

通过 [[CS106L_Lecture_08_Class_Templates_and_Const_Correctness|L8]] 的 `FixedArray<T, N>` 理解：

```cpp
template <typename T, std::size_t N>
T sum(const FixedArray<T, N>& xs) {
    T result{};
    for (const auto& x : xs) result += x;
    return result;
}
```

`sum(a)` 能从 `a` 的类型推导 `T` 和 `N`。**函数模板令“处理固定容器的算法”不依赖某一个长度。**

---

## 2. Template Instantiation & Argument Deduction（Slides 11–17）

### 2.1 显式指定模板实参（Explicit Template Arguments）

```cpp
myMin<int>(10, 6);
myMin<double>(4.3, 2.1);
```

调用者在尖括号中指定 `T` 的值。注意：这个调用习惯上可称为“显式指定模板类型并实例化”，**严格术语并不等同于 `template int f<int>(...)` 那样的 explicit instantiation definition**。

### 2.2 编译器自动推导（Template Argument Deduction）

```cpp
myMin(10, 6);       // T = int
myMin(4.3, 2.1);    // T = double
```

编译器根据实参匹配参数类型，不需要每次写 `<int>`。

**注意：对同一个 `T` 的多个参数进行推导时，需要得到相容的推导结果。**

```cpp
myMin(3, 2.5);   // 错：第一个推导 int，第二个推导 double
```

哪怕 `int` 可以转换为 `double`，函数模板推导也不会随意选择 `T = double`。可以显式指定：

```cpp
myMin<double>(3, 2.5);  // 3 转为 double，可调用
```

> [!warning] “隐式类型转换”与“模板实参推导”不是同一回事
> 普通函数 `void f(double, double)` 可以接受 `(3, 2.5)`；但 `template<typename T> void f(T,T)` 不会为了找出唯一的 `T` 而自行决定将 `int` 提升为 `double`。

### 2.3 讲义陷阱：字符串字面量不是 std::string

```cpp
#include <algorithm>
#include <string>

// 不要用它获取字典序最小的字符串：
auto result = std::min("Preston", "Emily");
```

两个字符串字面量可在此场景下退化为 `const char*`，而指针 `<` 不代表字符串的字典序比较。对于无关数组的指针关系比较，结果不能用来推断字符串内容顺序。

正确：

```cpp
std::string a = "Preston";
std::string b = "Emily";
const std::string& smaller = std::min(a, b);
```

也可写 `std::min<std::string>("Preston", "Emily")`；但**`std::min` 返回 `const T&`，在传入临时 `std::string` 时不要将返回引用保存在表达式结束后继续使用**。直接接收为一个新的 `std::string` 值则没问题。

### 2.4 讲义陷阱：`106L` 与 `107`

```cpp
// std::min(106L, 107);       // 推导失败：long vs int
std::min<long>(106L, 107);  // 显式指定 long
```

`106L` 的后缀 `L` 表示 `long`，而 `107` 默认是 `int`。

---

## 3. 不同类型的函数参数：T、U 和 auto（Slides 18–19）

当两个参数类型不同时，允许使用两个类型模板参数：

```cpp
template <typename T, typename U>
auto myMin(T a, U b) {
    return a < b ? a : b;
}
```

```cpp
auto a = myMin(3, 2.5);  // double，值 2.5
auto b = myMin(7.2, 10); // double，值 7.2
```

推导发生在多个层次：

1. **模板实参推导**：`T = int`，`U = double`。
2. **表达式类型规则**：数值类型条件表达式 `a < b ? a : b` 通常进行算术类型转换，这里得到 `double`。
3. **函数 `auto` 返回类型推导**：返回 `double`。

> [!note] `auto` 不是“返回运行时动态类型”
> 函数模板的每一个具体特化仍然有编译期确定的返回类型。`auto` 也不会自动修复不合法的运算（例如 `a < b` 不存在）。

**额外限制：** 对于不相关的用户自定义类型，`?:` 未必能形成合法公共类型；对于引用、数组、用户定义转换等场景，还需具体分析。教学示例主要针对常见数值类型。

---

## 4. Activity 2：`average(2, 7)` 为何不是 4.5？（Slide 20）

讲义示例：

```cpp
template <typename T>
T average(T a, T b) {
    return (a + b) / 2;
}
```

调用：

```cpp
auto result = average(2, 7); // 4，不是 4.5
```

分析：

- 两个实参都是 `int`，因此 `T = int`。
- `(2+7)/2` 进行**整数除法**，结果为 `4`。
- 返回类型也已经固定为 `int`。

一个适用于常见数值类型的教学改写：

```cpp
template <typename T>
double average(T a, T b) {
    return (static_cast<double>(a) + static_cast<double>(b)) / 2.0;
}
```

这样 `average(2,7)` 才是 4.5。对于精度要求高、极大整数或通用自定义数值类型的程序，应另行定义返回策略，而不是强行都转为 `double`。

> [!important] 泛型不等于数学语义完全一致
> 相同模板函数在 `int`、`double`、自定义类型下的运算可能具有不同的精度、溢出行为或含义。设计模板时要同时思考**操作是否合法**和**操作是否符合预期语义**。

---

# Part II — Concepts（概念与类型约束，C++20）

## 5. 为什么需要 Concepts？（Slides 21–30）

看一个只在某种类型上能正常运作的模板：

```cpp
template <typename T>
T myMin(T a, T b) {
    return a < b ? a : b;
}
```

它隐含要求：

- `a < b` 必须是合法表达式；
- 其结果应能够作为条件判断；
- 返回值要能按声明的 `T` 构造。

若类型没有 `<`，编译器在实例化模板函数体时依然会报错。Concepts 的目标**不是让模板首次具备类型检查**，而是把要求提前写进接口，并在约束不满足时给出更清楚的报错。

讲义的类 `std::find` 示例：

```cpp
template <typename It, typename Value>
It findValue(It first, It last, const Value& value) {
    for (; first != last; ++first) {
        if (*first == value) return first;
    }
    return last;
}
```

它对 `It` 施加了隐式要求：`!=`、`++`、`*`；对解引用结果和值施加了 `==` 要求。

`findValue(1,3,6)` 在 `It=int` 时会失败，因为 `*first` 并不合法。

### 5.1 定义一个 Comparable Concept（Slide 31）

```cpp
#include <concepts>

template <typename T>
concept Comparable = requires(T a, T b) {
    { a < b } -> std::convertible_to<bool>;
};
```

拆解：

- `concept Comparable = ...`：声明一个名为 `Comparable` 的**编译期类型约束**。
- `requires(T a, T b) { ... }`：requires-expression，用来描述合法表达式要求。
- `{ a < b }`：复合要求，检查表达式能否成立。
- `-> std::convertible_to<bool>`：进一步约束表达式结果类型可以转换为 `bool`。

它不保证 `<` 满足传递性等所有数学公理；Concept 对表达式是否满足这些语义性质的检查并非自动数学证明。

### 5.2 使用 Concept 的两种典型写法（Slide 32）

**写法 A：requires-clause**

```cpp
template <typename T>
requires Comparable<T>
T myMin(const T& a, const T& b) {
    return a < b ? a : b;
}
```

**写法 B：受约束的模板类型参数**

```cpp
template <Comparable T>
T myMin(const T& a, const T& b) {
    return a < b ? a : b;
}
```

二者对于这里的 `T` 表达同一约束。选择看可读性和代码组织。

### 5.3 我的追问：为什么不直接内嵌到 template 后面？（重要）

**答案：可以内嵌！** 不要求所有 Concept 必须起独立名字。直接写：

```cpp
#include <concepts>

template <typename T>
requires requires(T a, T b) {
    { a < b } -> std::convertible_to<bool>;
}
T myMin(const T& a, const T& b) {
    return a < b ? a : b;
}
```

这里出现了 `requires requires`，但它们不是重复的错误语法：

| 第一个 `requires` | 第二个 `requires` |
|---|---|
| **requires-clause** | **requires-expression** |
| “本模板受到以下约束” | “检查 T 的两个对象能否进行这些表达式操作” |
| 位于模板声明的约束位置 | 构造一个布尔约束表达式 |

也可以只检查运算符表达式的合法性（要求更弱）：

```cpp
template <typename T>
requires requires(T a, T b) { a < b; }
T myMin(const T& a, const T& b) {
    return a < b ? a : b;
}
```

> [!warning] 不能直接写成 `template <requires ...>`
> `template <typename T> requires ...` 才是这种内嵌 requires 子句的写法；`template <Comparable T>` 则要求 `Comparable` 已是一个命名 Concept。

**何时单独命名？** 约束会在多个算法中复用、约束逻辑较复杂、想改善接口可读性时。只用一次的短约束可以直接内嵌。

### 5.4 标准库 Concepts（Slides 34–36）

| Concept | 描述 |
|---|---|
| `std::integral<T>` | 整数类型 |
| `std::floating_point<T>` | 浮点类型 |
| `std::same_as<T,U>` | 两类型相同 |
| `std::convertible_to<T,U>` | 符合转换要求 |
| `std::input_iterator<It>` | 具备输入迭代器相应能力 |
| `std::totally_ordered<T>` | 比仅有 `<` 更强的排序接口约束 |

例如：

```cpp
#include <concepts>

template <std::floating_point T>
T square(T x) {
    return x * x;
}

// square(2.0); // 可用
// square(2);   // 不满足 floating_point，编译失败
```

或者让泛型查找显式要求输入迭代器：

```cpp
#include <iterator>

template <std::input_iterator It, typename Value>
It findValue(It first, It last, const Value& value) {
    for (; first != last; ++first) {
        if (*first == value) return first;
    }
    return last;
}
```

这是教学上的简化约束。完整通用算法还需考虑值的比较规则、终止迭代器与迭代器类型的兼容性等。标准库中的 Concepts 提供了更丰富的组合方式。

> [!tip] 编译标准
> `concept` / `requires` 需要 **`-std=c++20`**：
> ```bash
> g++ -std=c++20 -Wall -Wextra -Wpedantic main.cpp -o main
> ```
> 用 C++17 编译 Concepts 报语法错误，并不表示你的约束写法一定有问题。

---

# Part III — Variadic Templates（可变参数模板）

## 6. 为什么需要任意数量参数？（Slides 37–42）

例如，希望：

```cpp
minimum(5);                      // 5
minimum(6, 7);                   // 6
minimum(106,107,111,112,143);    // 106
```

如果为每一种参数数量编写重载，工作量会随参数数量不断增加。

可变参数模板把“参数个数”也抽象出来：

```cpp
template <typename... Args>
void foo(const Args&... args);
```

- `typename... Args`：**模板类型参数包**，可以包含零个或多个类型。
- `const Args&... args`：**函数参数包**，声明了相应数目的函数实参。
- `args...`：**参数包展开**，按语言规则展开为一个逗号分隔的实参序列。

不要将 `args` 当作一个 `std::vector` 或元组，它不是单独的普通变量。

### 6.1 参数包展开的直觉

```cpp
template <typename... Args>
void forwardToPrinter(const Args&... args) {
    somePrinter(args...);
}
```

当 `args...` 表示 3 个实参时，调用可以理解为 `somePrinter(arg1,arg2,arg3)`。

> [!warning] `args` 与 `args...` 不一样
> 你在实际练习中曾写 `myMin(args)`，这是无法把参数包作为一个普通变量传入函数的；正确为 `myMin(args...)`。

---

## 7. Base Case + Recursive Case：递归处理参数包（Slides 43–45）

**讲义示例改写为独立可编译的 C++17 版本：**

```cpp
#include <iostream>

// Base case：只剩一个数

template <typename T>
T minimum(const T& value) {
    return value;
}

// Recursive case：先计算其余数的最小值

template <typename T, typename... Args>
auto minimum(const T& value, const Args&... args) {
    auto m = minimum(args...);
    return value < m ? value : m;
}

int main() {
    std::cout << minimum(6, 7, 8, 9) << '\n';  // 6
}
```

### 7.1 为什么必须有 Base Case？

递归调用时，参数个数不断减少，直到只剩一个：

```text
minimum(6, 7, 8, 9)
    minimum(7, 8, 9)
        minimum(8, 9)
            minimum(9)  <-- Base case, 返回 9
        min(8, 9) -> 8
    min(7, 8) -> 7
min(6, 7) -> 6
```

数学上：

$$
\operatorname{min}(x_1,\ldots,x_n)
=\min\bigl(x_1,\operatorname{min}(x_2,\ldots,x_n)\bigr),\qquad
\operatorname{min}(x_1)=x_1.
$$

- `minimum(args...)`：递归处理**剩余参数**。
- `auto m`：保留递归结果的推导类型，而不是一律强制转换为第一参数的 `T`。
- `return value < m ? value : m;`：选择当前值与递归结果中的较小者。

**关键提醒：** 模板实例化和函数类型检查发生在编译期，但真正的值比较/递归调用不一定在编译期执行。

### 7.2 std::print（Slide 46，C++23）

```cpp
#include <print>

int main() {
    std::print("Hello, world!");
    std::println("And hello {}{}!", 106, 'L');
}
```

这里的格式字符串参数是可变数量、不同类型实参的实际用例；**并非 C++17 代码**，要求 C++23 和支持 `<print>` 的标准库。

---

# Part IV — 我的实际编程练习（已完成）

## 8. Exercise 1：通用 findValue（自己一次写对）

### 8.1 任务和正确思路

要求实现类似 `std::find` 的算法，可以用于 `vector<int>`、`list<string>` 和原生数组：

```cpp
template <typename Iterator, typename T>
Iterator findValue(Iterator first, Iterator last, const T& value) {
    auto it = first;
    if (first == last) return last;

    while (it != last) {
        if (*it == value) return it;
        it++;
    }
    return last;
}
```

这就是**本次自己写的版本**，逻辑是正确的。

可选的代码整理（不是修复错误）：

```cpp
template <typename Iterator, typename T>
Iterator findValue(Iterator first, Iterator last, const T& value) {
    for (auto it = first; it != last; ++it) {
        if (*it == value) return it;
    }
    return last;
}
```

为什么更简洁？

- 不需要提前单独判断空区间：`first == last` 时循环直接跳过。
- `++it` 是习惯用法，对某些迭代器避免生成旧值；现代优化编译器对简单指针/迭代器往往没有可观察性能差别。
- 函数只依赖**迭代器的操作能力**，不依赖容器具体类型。

### 8.2 正确测试（C++17）

```cpp
#include <cassert>
#include <list>
#include <string>
#include <vector>

template <typename Iterator, typename T>
Iterator findValue(Iterator first, Iterator last, const T& value) {
    for (auto it = first; it != last; ++it) {
        if (*it == value) return it;
    }
    return last;
}

int main() {
    std::vector<int> a{1, 2, 3, 2};
    auto it = findValue(a.begin(), a.end(), 2);
    assert(it == a.begin() + 1);
    assert(findValue(a.begin(), a.end(), 100) == a.end());

    std::list<std::string> names{"Alice", "Bob", "Charlie"};
    auto nameIt = findValue(names.begin(), names.end(), std::string{"Bob"});
    assert(nameIt != names.end() && *nameIt == "Bob");

    int raw[] = {10, 20, 30, 40};
    assert(findValue(raw, raw + 4, 30) == raw + 2);
}
```

联系 [[CS106L_Lecture_06_Iterators_and_Pointers|L6]]：**指针也可以作为迭代器**。`raw` 在函数调用中转换为 `int*`，实现与容器迭代器共用。

---

## 9. Exercise 2：myMin 的混合类型与返回类型错误

### 9.1 自己写的初版

```cpp
template <typename T, typename U>
T myMin(const T& value, const U& value2) {
    if (value > value2) return value2;
    return value;
}
```

比较方向正确，但 **`T` 是第一参数类型，不等于两个类型比较后的自然返回类型**。

```cpp
auto x = myMin(3, 2.5);
```

推导 `T = int`，`U = double`。`2.5` 会被转换为 `int` 返回 `2`。这不是模板实参推导失败，而是**函数声明把返回类型固定为 T**。

### 9.2 修正版

```cpp
template <typename T, typename U>
auto myMin(const T& a, const U& b) {
    return a < b ? a : b;
}
```

对于这里的算术类型，整个条件表达式有公共结果类型，`auto` 根据它推导返回类型：

```cpp
static_assert(std::is_same_v<decltype(myMin(3, 2.5)), double>);
```

此句需 `#include <type_traits>`，测试返回类型为 `double`。**不是因为 `auto` 不受约束，而是表达式本身的类型规则决定了结果。**

---

## 10. Exercise 3：Variadic myMin 的真实错误

### 10.1 自己写的初版

```cpp
template <typename T, typename... Args>
T myMin(const T& value, const Args&... args) {
    T m = myMin(args);                         // 错误 1
    return m > myMin(value) ? myMin(value) : m; // 可简化
}
```

- **错误 1：** `args` 是参数包，不是普通变量，应写 `args...`。
- **潜在问题：** `T m` 会把递归结果转换成外层首参数类型；不同数值类型可能导致精度损失。
- **冗余：** `myMin(value)` 只有一个参数，返回的就是 `value`，没有必要再调用它。

### 10.2 修正并保留递归思路

```cpp
template <typename T>
T myMin(const T& value) {
    return value;
}

template <typename T, typename U>
auto myMin(const T& a, const U& b) {
    return a < b ? a : b;
}

template <typename T, typename... Args>
auto myMin(const T& value, const Args&... args) {
    auto m = myMin(args...);
    return value < m ? value : m;
}
```

测试：

```cpp
#include <cassert>

int main() {
    assert(myMin(3, 5) == 3);
    assert(myMin(3, 2.5) == 2.5);
    assert(myMin(3, 5, 1, 7) == 1);
    assert(myMin(3.5, 2.5, 1.5) == 1.5);
    assert(myMin(8) == 8);
}
```

这属于**教学示例**，适用于测试的常见数值类型；不自动保证任意类型组合都能安全处理。

---

## 11. Function Template Overloading：为什么双参数版先被选中？

这是这次学习中的一次重要追问。

现有三个函数：

```cpp
template <typename T>
T myMin(const T& value);                     // V1

template <typename T, typename U>
auto myMin(const T& a, const U& b);            // V2

template <typename T, typename... Args>
auto myMin(const T& value, const Args&... args); // V3
```

当调用 `myMin(3,5)` 时，**不是从上往下逐个看，遇见第一个合适版本就停下来**。

正确的理解路线：

1. 名称查找得到当前调用点可见的候选函数。
2. 进行模板实参推导和可行性检查，剔除不匹配的候选。
3. 比较匹配质量；对合适的函数模板应用模板偏序等规则。
4. 对 `(3,5)`，固定双参数模板 V2 相对于可变参数模板 V3 更特化，故选择 V2。

| 调用 | V1 | V2 | V3 | 最终选择 |
|---|---|---|---|---|
| `myMin(8)` | 可行 | 不可行 | 可行（参数包为空） | V1 |
| `myMin(3,5)` | 不可行 | 可行 | 可行 | V2 |
| `myMin(3,5,1)` | 不可行 | 不可行 | 可行 | V3 |

> [!important] Template Partial Ordering（模板偏序）
> 不是“普通函数排前面”、“先声明者优先”或“谁先匹配就停”。对于本例，固定双参数模板比对应参数包形式更特化；一般重载决议还涉及转换序列等更复杂的标准规则。

### 11.1 一个容易忽略的工程细节：声明的可见性

**重载决议并不依赖源代码中候选函数的顺序排名**，但某个函数在调用点是否已声明、模板内部名称查找的规则，仍可能受到代码组织顺序影响。这是不同层次的机制。现阶段先确保三个函数模板都在调用处可见。

### 11.2 可编译的打印版本用于观察调用

```cpp
#include <iostream>

template <typename T>
T myMin(const T& x) {
    std::cout << "V1\n";
    return x;
}

template <typename T, typename U>
auto myMin(const T& a, const U& b) {
    std::cout << "V2\n";
    return a < b ? a : b;
}

template <typename T, typename... Args>
auto myMin(const T& first, const Args&... rest) {
    std::cout << "V3\n";
    auto m = myMin(rest...);
    return first < m ? first : m;
}

int main() {
    myMin(3, 5);     // V2
    myMin(3, 5, 1);  // V3 然后 V2
}
```

---

# Part V — Bonus：Template Metaprogramming（TMP）

## 12. Factorial<N>：为什么这是编译期计算？（Slides 48–50）

课件的经典案例：

```cpp
template <int N>
struct Factorial {
    static constexpr int value = N * Factorial<N - 1>::value;
};

template <>
struct Factorial<0> {
    static constexpr int value = 1;
};

static_assert(Factorial<5>::value == 120);
```

这里与一般的 `factorial(5)` 运行期递归不同：

- `Factorial<5>` 是模板的某个特化。
- 其 `value` 定义依赖 `Factorial<4>::value`，依此类推。
- `template <> struct Factorial<0>` 是**显式特化**，充当终止条件。
- 得到的 `Factorial<5>::value` 是编译期常量。

但这是讲解模板实例化与显式特化机制的**教学案例**，不等于现实项目需要用 TMP 计算每个阶乘。

### 12.1 我的质疑：既然 5! = 120，为什么不直接写 120？

这个问题完全合理。**如果只想获得一个已知数字，直接写 `constexpr int n = 120` 通常更简单，也更可维护。**

编译期计算的真正价值在于：有些 C++ 位置**必须使用编译期常量**，并且编译期结果可能随模板参数改变。

联系 L8：

```cpp
#include <array>
#include <cstddef>

template <std::size_t R>
struct Stencil {
    std::array<double, 2 * R + 1> coefficients{};
};

Stencil<2> fivePoint;   // 内部系数长度 5
Stencil<3> sevenPoint;  // 内部系数长度 7
```

`2 * R + 1` 不是需要人为手算、重复写进代码的魔法常量，而是编译器为了定义对应**具体类型**必须计算的模板实参。

另一种需求是**类型层面的计算**：

```cpp
#include <type_traits>

using Result = std::common_type_t<int, double>; // double
static_assert(std::is_same_v<Result, double>);
```

这里计算出来的是一个**类型**，而不是简单整数。这是泛型库中 TMP 的重要实际用途。

### 12.2 编译期和运行期设计都合理

**编译期固定容量：**

```cpp
template <std::size_t R>
struct Stencil {
    std::array<double, 2 * R + 1> coefficients{};
};
```

**运行期大小：**

```cpp
#include <vector>

struct DynamicStencil {
    explicit DynamicStencil(std::size_t radius)
        : coefficients(2 * radius + 1) {}

    std::vector<double> coefficients;
};
```

网格尺寸依赖运行期输入时，`vector` 是很自然的方案；尺寸由编译期算法配置决定时，模板参数也很自然。**模板元编程不意味着每个问题都必须在编译期解决，更不保证性能一定更好。**

---

## 13. constexpr 与 consteval（Slide 52）

### 13.1 constexpr：允许在常量表达式环境中调用

```cpp
constexpr int factorial(int n) {
    int result = 1;
    for (int i = 2; i <= n; ++i) result *= i;
    return result;
}

constexpr int n = factorial(5); // 编译期求值得到 120
int k = 4;
int m = factorial(k);           // 合法，可在运行期计算
```

`constexpr` 函数并不强制**所有调用**在编译期执行。只有必须得到编译期常量的场景才会强制常量求值。

### 13.2 consteval：要求即时函数的调用满足常量求值（C++20）

```cpp
consteval int twice(int x) { return 2 * x; }

constexpr int a = twice(5); // 合法

int n = 5;
// int b = twice(n);         // 不合法：n 不提供常量表达式
```

| `const` | `constexpr` | `consteval` |
|---|---|---|
| 限制通过某对象/访问路径进行修改 | 对变量要求常量表达式初始化；用于函数时支持常量求值 | 用于即时函数，要求调用按规则常量求值 |
| `const int n = runtime();` 可能合法 | `constexpr int n = runtime();` 在 `runtime()` 不能常量求值时非法 | `consteval f(runtimeValue)` 通常非法 |

### 13.3 编译器优化 ≠ 编译期接口语义

```cpp
int x = 3 * 4 * 5;
```

优化编译器也可能直接将结果 60 写入机器码。**不必写 TMP 才能常量折叠。** 但是，如果结果要参与 `std::array<T,N>`、模板类型定义或者 `static_assert`，就需要能在语言规则下形成常量表达式，而不仅仅依赖优化器“碰巧算出来”。

---

## 14. When to use templates?（Slide 53）

讲义最后强调三种动机：

1. **让编译器自动完成重复的泛型编码任务**：Function Templates、Variadic Templates。
2. **表达并检查类型要求、改善约束相关错误信息**：Concepts。
3. **确实需要编译期信息或计算**：TMP、`constexpr`、`consteval`。

结合这次学习，重要的决策原则是：

> [!tip] 先问“是否解决真实需求”，再问“是否用了高级语法”
> 对于已知常量，直接写常量；对于类型相关的通用算法，优先考虑模板；对于复用或复杂约束，考虑 Concepts；对于运行时才知道的数据，使用运行期数据结构与计算通常更合适。

---

# Part VI — 高频错误、复习与自测

## 15. 我的实际错误速查

| 问题代码/想法 | 问题本质 | 正确理解 |
|---|---|---|
| `myMin(3,2.5)` 套用单一 `T` 的版本 | `T` 被分别推导为 `int`、`double`，冲突 | 指定类型或设计两个类型参数 `T,U` |
| `T myMin(const T&,const U&)` | 结果被强制返回为首参数类型 T | 数值教学例子可用 `auto` 配合一个统一的条件表达式 |
| `myMin(args)` | 参数包不能当单个普通变量传入 | `myMin(args...)` 才执行参数包展开 |
| `T m = myMin(args...)` | 递归结果可能被转换为外层 `T` | `auto m = ...` 减少不必要的强制类型转换 |
| `myMin(value)` 在递归中重复调用 | 不影响基本逻辑，但冗余 | 直接比较 `value` 与 `m` |
| “编译器从上往下找到可用函数就停” | 忽略重载决议 | 候选集合 → 可行性 → 最佳匹配/模板偏序 |
| “Concept 必须先单独定义” | 混淆命名 Concept 和内嵌约束 | `template<typename T> requires requires(...) {...}` 合法 |
| “TMP 的意义就是提前计算已知常量” | 将示例当成实际目标 | 编译期类型/大小/约束和泛型配置才是重要用途 |

> [!success] 这次学习中已掌握的要点
> - `findValue` 一次完成，迭代器遍历与返回值处理正确。
> - 能自行设计 `myMin` 的单参数基例和递归版，并理解参数包展开。
> - 已理解 `const T&` 与返回类型的关系，以及模板重载不是按书写顺序选择。
> - 已理解 Concepts 的动机，并主动追问**为什么不直接在函数模板中内嵌 `requires`**。
> - 已能区分“模板元编程为了展示机制的阶乘例子”和具有实际作用的编译期配置、类型推导。

## 16. 必会知识检查表

- [x] 理解函数模板与类模板的区别。
- [x] 知道显式模板实参和模板实参推导的区别。
- [x] 了解 `T`、`U` 混合类型与 `auto` 的返回类型规则。
- [x] 能实现依赖基本迭代器操作的 `findValue`。
- [x] 能解释 Concepts 为何需要，以及 `requires` 可以内嵌。
- [x] 能解释 `typename... Args`、`args...`、Base Case。
- [x] 能说明 V2/V3 重载为何通过模板偏序选择。
- [x] 了解 `Factorial<N>` 的显式特化和编译期计算机制。
- [x] 理解 `constexpr` 与 `consteval` 的基本区别。

## 17. 四道自测题（折叠答案）

### Q1 — 为什么下列调用失败？

```cpp
template <typename T>
T twice(T a, T b) { return a + b; }

auto r = twice(1, 2.5);
```

> [!question]- 答案
> 同一 `T` 从两个参数分别推导为 `int` 和 `double`，推导冲突；函数名或返回类型不是根本原因。可以使用 `twice<double>(1,2.5)`，或者改为两个类型模板参数。

### Q2 — `requires requires` 是在重复写吗？

```cpp
template <typename T>
requires requires(T a, T b) {
    { a < b } -> std::convertible_to<bool>;
}
```

> [!question]- 答案
> 不是。前者是 `requires-clause`，将约束附在模板声明上；后者是 `requires-expression`，定义类型必须满足的具体表达式要求。需要 C++20。

### Q3 — `myMin(3, 5)` 为什么选固定双参数版？

> [!question]- 答案
> 单参数版不匹配；双参数版和可变参数版都可能可行；模板偏序判定固定的双参数模板相对于参数包形式更特化，故选择前者。不是因为它先写在源代码里。

### Q4 — 为什么 `Stencil<3>` 可以包含 `std::array<double,7>`，但不能把 cin 读入的 n 用作任意模板大小？

> [!question]- 答案
> 非类型模板参数要满足编译期常量表达式规则。模板参数 `R=3` 已知，`2*R+1=7` 可在编译期计算；`std::cin` 获取的值在运行期才有，无法直接用于实例化指定固定大小的模板类型。运行期大小应使用 `std::vector` 等动态结构。

---

## 18. 最后总结：我应该记住什么？

**泛型算法**的关键，不在于会套用 `template<typename T>`，而在于理解它依赖哪些能力（迭代器操作、比较、转换），以及怎样让这些要求被编译器正确检查。

**本讲核心三句话：**

1. `template` 让同一份算法适用于不同类型；函数模板可以根据函数实参推导类型。
2. `requires` / Concepts 将模板对类型的操作要求显式化；可变参数模板进一步适应不定数量的实参。
3. 编译期计算和 TMP 是解决特定编译期需求的工具，不是所有已知数字都要用模板重新算一遍。

**下一步：** 进入 Lecture 10；遇到项目里真实的复杂模板再返回补充高级 TMP，不必在现在钻研每一种模板技巧。
