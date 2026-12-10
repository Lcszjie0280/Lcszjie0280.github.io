---
title: "CS106L Lecture 2 — Types and Structs"
aliases:
  - "CS106L L2 类型与结构体"
  - "CS106L Lecture 2"
course: "Stanford CS106L Fall 2026"
lecture: 2
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-02-TypesAndStructs.pdf"
tags:
  - cpp
  - CS106L
  - programming-notes
  - types
  - structs
status: reviewed
---

# CS106L Lecture 2 — Types and Structs

> [!info] 课程信息
> **课程：** Stanford CS106L · Fall 2026  
> **主题：** Types and Structs（类型与结构体）  
> **讲义：** [2026Fall-02-TypesAndStructs.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-02-TypesAndStructs.pdf)（89 页）  
> **本文范围：** 讲义核心内容 + 课后对 `std::pair`、`using` 和求根练习的延伸讨论。  
> **编译建议：** 本讲主要代码可用 C++11；文末提及的结构化绑定需要 C++17。

> [!abstract] 一句话总结
> **C++ 是编译型、静态类型语言；`struct` 用来定义有明确字段的新类型，`std::pair` 组合两个值，`using` 给已有类型起别名，`auto` 让编译器推断类型。**

## 0. 本讲知识框架

1. **Compile Time vs Run Time（约第 8–32 页）**：编译与运行、编译期错误和运行期错误。
2. **Static Typing（约第 33–48 页）**：基础类型、`int` 与 `size_t`、整数除法、类型转换和函数重载。
3. **Structs（约第 51–60 页）**：为什么需要自定义类型、定义字段、初始化、函数返回结构体。
4. **C++ Standard Library（约第 63–69 页）**：`std::`、命名空间、头文件 `#include`。
5. **Code Demo / Improving Our Code（约第 72–86 页）**：求解一元二次方程、嵌套 `std::pair`、`using`、`auto`。

---

## 1. Compile Time vs Run Time：编译期与运行期

### 1.1 C++ 程序从源代码到执行

一个常见的简化流程：

```text
源代码 main.cpp
     |
     v
编译器（Compile Time）
     |
     v
可执行程序
     |
     v
程序运行（Run Time）
```

- **Compile Time（编译期）**：编译器处理源代码、进行语法与类型检查并生成程序所需的产物。
- **Run Time（运行期）**：可执行程序被实际执行，读取输入、计算结果、输出信息。

```cpp
#include <iostream>

int main() {
    std::cout << "Hello, CS106L!\n";
    return 0;
}
```

常用编译命令（Linux/macOS）：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic main.cpp -o main
./main
```

> [!note] 讲义的教学简化
> Slides 主要用“解释器逐步执行”和“编译器先编译再执行”对比 Python 与 C++。这有助于入门，但不是所有语言实现的完整模型：Python 通常还会产生字节码；编译/解释与静态/动态类型是两个不同维度。

### 1.2 编译期错误（Compile-Time Error）

```cpp
#include <iostream>
#include <string>

int main() {
    std::string hello = "Hello";
    std::string world = "World";
    // std::cout << hello * world; // 编译失败：std::string 没有这样的乘法
}
```

问题在于编译器找不到接受两个 `std::string` 的 `operator*`。

**结果：** 编译失败，程序不能像正常编译成功时那样进入运行阶段。

### 1.3 运行期错误（Run-Time Error）

例如 Python：

```python
print("Running...")
hello = "Hello"
world = "World"
print(hello * world)
```

第一行可能已经输出，然后执行到字符串相乘时才抛出 `TypeError`。

但要注意：**C++ 同样可能发生运行期错误**，例如数组越界导致未定义行为、访问无效内存，或文件打开失败等。编译器能抓住很多错误，但不能保证程序在运行时一定正确。

> [!important] 核心区别
> **编译成功 ≠ 程序逻辑正确**；**静态类型检查 ≠ 能发现全部错误**。

---

## 2. Statically Typed Languages：静态类型

### 2.1 静态类型是什么？

在 C++ 中，一个变量的类型在编译期确定，变量不能在运行中突然变成另一种类型。

```cpp
int x = 10;
x = 20;       // 合法：仍然是 int
// x = "hello"; // 不合法：不能把字符串字面量赋给 int
```

Python 的变量名则可以先绑定整数对象，再绑定字符串对象：

```python
x = 10
x = "hello"  # 合法
```

**要区分：** 变量的**类型**与变量当前保存的**值**不是一回事。

### 2.2 常见类型速查

| 类型 | 说明 | 例子 |
|---|---|---|
| `int` | 有符号整数 | `int n = -3;` |
| `double` | 双精度浮点数 | `double pi = 3.14;` |
| `bool` | 布尔类型 | `bool ok = true;` |
| `char` | 字符类型 | `char c = 'A';` |
| `std::string` | 标准库字符串 | `std::string s = "Hi";` |
| `std::size_t` | 无符号大小类型 | 常由 `container.size()` 返回 |

> [!note] 内建类型和标准库类型
> `int`、`double`、`bool` 是语言的内建类型；`std::string` 是标准库提供的类类型，不属于语言内建基本类型。

### 2.3 `int` 与 `size_t` 的区别

```cpp
int a = -5;
std::size_t b = 5;
```

- `int` 可以保存负整数。
- `std::size_t` 是无符号整数类型，常用于表示对象大小或容器元素数量。
- `std::string::size()`、`std::vector::size()` 返回无符号大小类型（常写作 `std::size_t`）。

危险例子：

```cpp
std::size_t n = -5; // 允许转换，但结果不是 -5
```

在常见 64 位平台上，结果是一个非常大的正整数：

```text
18446744073709551611
```

不要混淆有符号数与无符号数，尤其是比较、减法与循环边界。

```cpp
#include <vector>
#include <cstddef>

std::vector<int> values{10, 20, 30};
for (std::size_t i = 0; i < values.size(); ++i) {
    // 使用 values[i]
}
```

> [!warning] 无符号减法
> 当 `i` 是 `std::size_t` 且值为 0 时，`i - 1` 不会得到 -1，而会发生无符号回绕；不要直接写 `for (std::size_t i = n - 1; i >= 0; --i)`。

### 2.4 整数除法：先计算表达式，再赋值

```cpp
int a = 5 / 2;         // 2
double b = 5 / 2;      // 2.0
double c = 5.0 / 2;    // 2.5
```

原因：`5 / 2` 的两个操作数都是整数，因此先得到整数结果 2；赋值给 `double` 不会使已经完成的除法重新计算。

想要浮点除法，可以确保至少一个操作数是浮点数：

```cpp
double average = 5.0 / 2;
```

### 2.5 类型转换（Cast）

讲义提到 C 风格显式转换：

```cpp
double x = 5.7;
int y = (int)x; // y == 5，小数被截断
```

现代 C++ 通常更推荐清楚地写出 `static_cast`：

```cpp
int y = static_cast<int>(x);
```

讲义示例中的：

```cpp
int roundLike(double x) {
    return (int)(x + 0.5);
}
```

对很多**非负**输入可以得到通常所说的四舍五入结果，但**对负数不普遍正确**，也需要考虑越界和浮点误差。

一般舍入需求可考虑：

```cpp
#include <cmath>
double result = std::round(-1.6); // -2.0
```

### 2.6 函数的返回类型与 `void`

```cpp
int half(int n) {
    return n / 2;
}

double halfDouble(double n) {
    return n / 2;
}

void printNumber(double x) {
    std::cout << x << '\n';
}
```

`void` 表示函数不返回一个值；`int`、`double` 等出现在函数声明最前面时表示其返回类型。

### 2.7 Function Overloading（函数重载）

```cpp
double axolotl(int x) {
    return static_cast<double>(x) + 3;
}

double axolotl(double x) {
    return x * 3;
}
```

调用：

```cpp
axolotl(2);   // 匹配 int 版本，结果 5.0
axolotl(2.0); // 匹配 double 版本，结果 6.0
```

> [!important] 函数重载由参数列表区分
> 函数名可以相同，但参数类型或参数数量等必须能够区分；**仅仅改变返回类型，不能形成合法重载**。

---

## 3. Structs：自己定义一种类型

### 3.1 为什么需要 `struct`？

讲义以学生身份信息为例：一个学生包含姓名、校园账号、学号。希望用一个函数返回这些信息。

如果将所有属性散落在独立变量中，数据之间的关联不清晰。`struct` 可以把它们组织成一个有意义的类型。

```cpp
#include <string>

struct StanfordID {
    std::string name;
    std::string sunet;
    int idNumber;
};
```

- `StanfordID`：新定义的类型名。
- `name`、`sunet`、`idNumber`：结构体的字段（fields）。
- 每个字段都有自己的类型。

### 3.2 创建对象和访问字段

```cpp
StanfordID id;
id.name = "THE Stanford Tree";
id.sunet = "theTREE";
id.idNumber = 2;
```

访问成员使用点运算符 `.`。

更简洁的初始化：

```cpp
StanfordID id{"THE Stanford Tree", "theTREE", 2};
```

这里的值依照 `struct` 字段的**声明顺序**对应。

> [!warning] 初始化陷阱
> `StanfordID id;` 中的 `int idNumber` 在未明确赋值前不一定有确定的初始值。若希望值初始化，可以写 `StanfordID id{};`。Lecture 3 将更系统地学习各种初始化形式。

### 3.3 函数返回结构体

函数仍然**返回一个对象**，只是这个对象可以包含多个字段：

```cpp
StanfordID issueNewID() {
    return {"THE Stanford Tree", "theTREE", 2};
}

int main() {
    StanfordID s = issueNewID();
    std::cout << s.name << " " << s.idNumber << '\n';
}
```

这就解决了“函数只写一个返回值，却想带回多项信息”的问题。

### 3.4 结构体不仅用于“存多个值”

`struct` 的另一个价值是表达数据**语义**：

```cpp
struct Point {
    double x;
    double y;
};
```

`p.x`、`p.y` 比 `p.first`、`p.second` 更能说明字段的含义。

---

## 4. C++ Standard Library：`std::` 和 `#include`

### 4.1 `std` 是什么？

`std` 是 C++ 标准库主要使用的命名空间（namespace）。

```cpp
#include <iostream>
#include <string>
#include <utility>

std::string name = "Alice";
std::pair<int, double> result{1, 2.5};
std::cout << name << '\n';
```

这里：

- `#include <string>`：引入声明，使 `std::string` 可用。
- `#include <utility>`：为了使用 `std::pair`。
- `#include <iostream>`：为了使用 `std::cout` 等输入输出设施。
- `std::`：显式指出名称来自 `std` 命名空间。

> [!note] `#include` 与 `std::` 各司其职
> 引入头文件解决**声明从哪里来**；命名空间限定解决**使用哪个名称**。二者不能相互替代。

### 4.2 为什么一般不推荐 `using namespace std;`？

```cpp
using namespace std;
```

它让 `std` 中的名称参与当前作用域的非限定查找，可能和自己定义的名称发生冲突，尤其是在大型项目和头文件中。

课程练习里，优先写：

```cpp
std::string name;
std::cout << name;
```

与下文的 `using Roots = ...;` 区分开：**定义类型别名**并不等于 `using namespace std;`。

### 4.3 哪里查 C++ 资料？

讲义推荐阅读 [cppreference](https://en.cppreference.com/w/cpp)，查找标准库类型、函数与语言特性。

---

## 5. `std::pair`：把两个值组合成一个对象

> [!note] 本节包含我们的课后延伸
> Slides 在求解一元二次方程时使用嵌套 `std::pair`；以下基础用法、`struct` 对比及类型推断细节结合了课后的练习讨论。

### 5.1 为什么需要 `pair`？

如果函数需要返回两个相关值，例如“和”与“差”：

```cpp
#include <utility>

std::pair<int, int> calculate(int a, int b) {
    return {a + b, a - b};
}
```

函数实际上返回的是**一个 `std::pair` 对象**，只不过其中有两个元素。

### 5.2 声明、访问、修改

```cpp
std::pair<int, double> p{10, 3.14};

std::cout << p.first << '\n';  // 10
std::cout << p.second << '\n'; // 3.14

p.first = 20;
p.second = 6.28;
```

基本结构：

```text
std::pair<T1, T2>
  ├─ first  : T1
  └─ second : T2
```

`T1`、`T2` 可以是不同类型，也可以是相同类型。

### 5.3 嵌套 pair

```cpp
std::pair<std::string, std::pair<double, double>> result{
    "Two real roots",
    {1.0, 2.0}
};
```

访问方式：

```cpp
result.first;         // "Two real roots"
result.second.first;  // 1.0
result.second.second; // 2.0
```

> [!tip] 配合下一讲 Lecture 3
> C++17 结构化绑定可以让访问更清晰：
> 
> ```cpp
> auto [status, roots] = result;
> auto [x1, x2] = roots;
> ```
> 
> 参见 [[CS106L_Lecture_03_Initialization_and_References|Lecture 3 — Initialization & References]]。

### 5.4 `std::make_pair`

```cpp
std::pair<int, double> p = std::make_pair(10, 3.14);
```

`std::make_pair` 可以根据传入的值推断 `pair` 元素类型。

```cpp
auto x = std::make_pair(0, 0);     // std::pair<int, int>
auto y = std::make_pair(0.0, 0.0); // std::pair<double, double>
```

对于声明了返回类型的函数，常常可以省略 `make_pair`：

```cpp
std::pair<double, double> roots() {
    return {1.0, 2.0};
}
```

### 5.5 `std::pair` 与 `struct` 的选择

| | `std::pair` | `struct` |
|---|---|---|
| 元素/字段数量 | 恰好两个 | 可以有多个 |
| 字段名称 | 固定为 `first`、`second` | 可以自定义 |
| 是否定义新类型 | 模板实例化得到类型 | 定义有自己身份的新类型 |
| 优点 | 简短、通用 | 字段含义清晰、易扩展 |

```cpp
using PointPair = std::pair<double, double>;

struct Point {
    double x;
    double y;
};
```

当两个元素只是临时组合的结果时，`pair` 很自然；当它们具有明确语义并可能继续扩展时，`struct` 通常更易维护。

---

## 6. `using`：给已有类型起别名

### 6.1 基本用法

Lecture 2 的求根函数原本返回：

```cpp
std::pair<bool, std::pair<double, double>>
```

这样的类型名称很长，于是可以写：

```cpp
using Roots = std::pair<double, double>;
using Solution = std::pair<bool, Roots>;

Solution solveQuadratic(double a, double b, double c);
```

`Roots` 和 `Solution` 是类型别名，并没有额外创建全新的、独立的类型。

### 6.2 同一个类型能有多个名字吗？

**能。** 这是我们课后深入讨论过的问题。

```cpp
using Roots = std::pair<double, double>;
using Result = std::pair<double, double>;
using Coordinates = Roots;
```

上述三个名字都指向相同类型：`std::pair<double, double>`。

```cpp
Roots r{1.0, 2.0};
Coordinates c{3.0, 4.0};
r = c; // 合法：同一种类型
```

甚至别名可以层层定义：

```cpp
using A = int;
using B = A;
using C = B;
// A、B、C 都是 int 的别名
```

### 6.3 `using` 不等于定义一个新类型

下面两个函数**不能**构成重载：

```cpp
using Roots = std::pair<double, double>;
using Point = std::pair<double, double>;

void print(Roots r) { /* ... */ }
// void print(Point p) { /* ... */ } // 错误：与上一个函数签名相同
```

因为编译器看到的参数类型实际上完全一样。

如果使用不同的 `struct`，情况就不同：

```cpp
struct Roots {
    double first;
    double second;
};

struct Point {
    double first;
    double second;
};

void print(Roots) { /* ... */ }
void print(Point) { /* ... */ } // 合法：两个独立类型
```

> [!important] 一句话区分
> `using` 为**已有类型引入新名字**；`struct` **定义一个新类型**。名字不同，不保证类型不同。

### 6.4 `using` 与类型安全（拓展）

```cpp
using Temperature = double;
using Energy = double;

Temperature t = 100.0;
Energy e = 200.0;
t = e; // 编译器允许：二者其实都是 double
```

如果需要编译器强制区分两个物理量，可使用不同的包装结构体：

```cpp
struct Temperature { double value; };
struct Energy { double value; };
```

这类技巧属于强类型设计的入门思路，但包装类型也意味着需要额外设计合理的运算和转换。

---

## 7. `auto`：让编译器推断变量类型

### 7.1 简化变量声明

```cpp
auto i = 1;         // int
auto x = 3.14;      // double
auto text = std::string("hello"); // std::string
```

讲义求根函数的调用：

```cpp
std::pair<bool, std::pair<double, double>> result = solveQuadratic(1, -3, 2);
```

可以直接写成：

```cpp
auto result = solveQuadratic(1, -3, 2);
```

编译器根据初始化表达式推断类型。

### 7.2 `auto` **不是**动态类型

```cpp
auto x = 10;    // 编译期推断为 int
// x = "hello"; // 编译错误：x 的类型不会变成字符串
```

> [!warning] `auto` 仍需要推断依据
> `auto x;` 通常不合法：没有初始化表达式，编译器无法推断普通变量的类型。

### 7.3 什么时候使用 `auto`？

- 类型很长、重复书写容易出错时：`auto result = solveQuadratic(...);`
- 迭代器或模板类型名称复杂时。
- 如果显式写 `int`、`double` 更利于阅读，写出类型也完全没问题。

`auto` 的目的不应该是隐藏一切信息，而是减少无意义的重复。

---

## 8. 综合练习：一元二次方程求根

> [!note] 来源区分
> Slides 的课堂演示返回 `std::pair<bool, std::pair<double,double>>`；下面的完整程序则根据你课后自己写的练习版本改进，使用字符串区分“无实根、重根、两个不同实根”，并补充了 `a == 0` 的边界检查。

### 8.1 数学背景

求解：

$$
ax^2+bx+c=0,\qquad a\ne0
$$

判别式：

$$
\Delta=b^2-4ac
$$

- $\Delta<0$：无实数根。
- $\Delta=0$：一个重根 $x=-b/(2a)$。
- $\Delta>0$：两个不同实数根：

$$
x_{1,2}=\frac{-b\pm\sqrt{\Delta}}{2a}
$$

### 8.2 改进后的完整程序

```cpp
#include <iostream>
#include <string>
#include <utility>
#include <cmath>

using Roots = std::pair<double, double>;
using Result = std::pair<std::string, Roots>;

Result solve(double a, double b, double c) {
    if (a == 0.0) {
        return {"Not a quadratic equation", {0.0, 0.0}};
    }

    double delta = b * b - 4.0 * a * c;

    if (delta < 0.0) {
        return {"No real roots", {0.0, 0.0}};
    }
    if (delta == 0.0) {
        double x = -b / (2.0 * a);
        return {"One real root", {x, x}};
    }

    double x1 = (-b + std::sqrt(delta)) / (2.0 * a);
    double x2 = (-b - std::sqrt(delta)) / (2.0 * a);
    return {"Two real roots", {x1, x2}};
}

int main() {
    double a = 1.0;
    double b = -3.0;
    double c = 2.0;

    auto result = solve(a, b, c);
    std::cout << result.first << '\n';

    if (result.first == "One real root") {
        std::cout << "Root: " << result.second.first << '\n';
    } else if (result.first == "Two real roots") {
        std::cout << "Roots: "
                  << result.second.first << ", "
                  << result.second.second << '\n';
    }
}
```

预期输出：

```text
Two real roots
Roots: 2, 1
```

### 8.3 这个程序综合使用了什么？

| 代码 | 知识点 |
|---|---|
| `using Roots = ...` | 给复杂类型起别名 |
| `using Result = ...` | 嵌套 `std::pair` 类型的简化 |
| `Result solve(...)` | 自定义的返回值类型写法 |
| `return {"...", {x1, x2}};` | 根据已知返回类型构造对象 |
| `auto result = solve(...)` | 类型推断 |
| `result.second.first` | 访问嵌套 `pair` 的成员 |

### 8.4 求根程序的边界与改进空间

1. **`a == 0`**：方程不再是二次方程。严格处理时还可以继续区分一次方程、恒等式、无解；这里约定统一报告“不是二次方程”。
2. **`delta == 0`**：对练习与简单输入足够；真实浮点计算中要考虑舍入误差与尺度，不宜盲目使用固定容差。
3. **无实根时的 `{0,0}`**：只是占位数据，调用者应先检查状态，不应把占位值误当为真实根。
4. **状态用字符串**：容易拼错，也不利于更严格的类型检查。将来可以使用 `enum class` 或有名称字段的 `struct` 改进。
5. **数值稳定性**：普通求根公式在某些系数组合下可能发生严重消去误差；这是后续数值计算中的进一步问题，而不是本次类型语法练习的重点。

---

## 9. 课后自测（先思考，再展开）

### Q1. 区分编译期错误和运行期错误

```cpp
std::string a = "Hello";
std::string b = "World";
// std::cout << a * b;
```

> [!success]- 展开答案
> 如果取消注释，通常会在**编译期**报错：不存在适合两个 `std::string` 对象相乘的运算符。

### Q2. `5 / 2` 赋值给 `double` 是多少？

```cpp
double x = 5 / 2;
```

> [!success]- 展开答案
> `x == 2.0`；因为整数除法先计算出 2，再转换为 `double`。想得到 2.5，应至少有一个浮点操作数。

### Q3. `std::pair` 的两个元素必须类型一样吗？

```cpp
std::pair<int, std::string> p{42, "answer"};
```

> [!success]- 展开答案
> 不需要相同。`p.first` 是 `int`，`p.second` 是 `std::string`。

### Q4. 不同的 `using` 名字是否形成不同的类型？

```cpp
using A = std::pair<double, double>;
using B = std::pair<double, double>;
```

> [!success]- 展开答案
> 不会。`A` 和 `B` 是同一个底层类型的两个别名；不能仅靠这些名字来重载同名函数。

### Q5. `auto` 可以让变量运行中换类型吗？

```cpp
auto x = 10;
// x = "hello";
```

> [!success]- 展开答案
> 不可以。`x` 的类型在编译期确定为 `int`，`auto` 只是自动推断类型，不是 Python 式动态类型。

### Q6. 讲义中的填空练习

为以下声明或函数填上合适类型：

```cpp
_____ a = "test";
_____ b = 3.2 * 5 - 1;
_____ c = 5 / 2;
_____ d(int foo) { return foo / 2; }
_____ e(double foo) { return foo / 2; }
_____ f(double foo) { return (int)(foo + 0.5); }
_____ g(double c) { std::cout << c << std::endl; }
```

> [!success]- 展开答案
> 依次为：`std::string`、`double`、`int`、`int`、`double`、`int`、`void`。留意 `c` 的整数除法，以及最后一行只打印而没有返回值。

### Q7. 修改求根练习（开放题）

要求自己实现：

1. 使用 `using Roots`、`using Result` 简化类型。
2. 用 `std::pair` 返回求根状态和两个根。
3. 检查 `a == 0`，分别测试 $\Delta<0$、$\Delta=0$、$\Delta>0$。
4. 尝试使用结构体为返回结果提供有意义的字段名。

> [!tip] 测试样例
> - `(a,b,c)=(1,-3,2)`：两个不同实根 1 和 2。
> - `(1,2,1)`：重根 -1。
> - `(1,0,1)`：无实根。
> - `(0,2,1)`：不是二次方程。

---

## 10. 速查表

| 语法 | 含义或提醒 |
|---|---|
| `int n = 10;` | 定义有符号整数变量 |
| `double x = 5 / 2;` | 整数除法后转为 2.0 |
| `std::size_t n = values.size();` | 容器大小常使用无符号类型 |
| `struct Student { ... };` | 定义新结构体类型 |
| `student.name` | 访问结构体字段 |
| `#include <utility>` | 使用 `std::pair` 所需头文件 |
| `std::pair<int,double> p{1,2.0};` | 一个对象中保存两个元素 |
| `p.first`、`p.second` | 访问 `pair` 元素 |
| `using Roots = std::pair<double,double>;` | 类型别名，不是新类型 |
| `auto result = solve(...);` | 编译期类型推断 |
| `using namespace std;` | 引入名称用于非限定查找，和类型别名不同 |
| `auto [x,y] = p;` | C++17 结构化绑定（Lecture 3 内容） |

> [!success] 本讲最重要的四句话
> 1. **C++ 在编译期做静态类型检查，但编译成功不代表程序不会出错。**
> 2. **`struct` 定义有名称字段的新类型；`std::pair` 组合两个元素。**
> 3. **`using` 让同一类型有多个名字，不会因此创建多个不同类型。**
> 4. **`auto` 省略重复的类型书写，但类型依然在编译期确定。**

## 11. 与下一讲衔接

下一讲：[[CS106L_Lecture_03_Initialization_and_References|Lecture 3 — Initialization & References]]。

其中最自然的衔接是：

```cpp
using Point = std::pair<double, double>;
Point p{1.0, 2.0};

auto [x, y] = p;         // C++17：从副本取得元素
auto& [rx, ry] = p;     // C++17：访问并可修改原对象元素
const auto& [cx, cy] = p; // C++17：不复制，只读访问
```

在 Lecture 2，我们学习了**如何组织和命名数据**；在 Lecture 3，我们学习**数据被初始化、复制、引用与传递时会发生什么**。
