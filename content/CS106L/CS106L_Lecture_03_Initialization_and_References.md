---
title: "CS106L Lecture 3 — Initialization & References"
aliases:
  - "CS106L L3 初始化与引用"
course: "Stanford CS106L Fall 2026"
lecture: 3
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-03-InitRef.pdf"
tags:
  - cpp
  - CS106L
  - Cpp17
  - programming-notes
status: reviewed
---

# CS106L Lecture 3 — Initialization & References

> [!info] 课程信息
> **课程：** Stanford CS106L, Fall 2026  
> **主题：** Initialization & References（初始化与引用）  
> **讲义：** [2026Fall-03-InitRef.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-03-InitRef.pdf)（61 页）  
> **建议编译标准：** C++17 或更高（因为使用结构化绑定）

> [!abstract] 一句话总结
> **初始化**决定对象如何获得初始值；**引用**提供访问已有对象的别名；**值类别**决定表达式能否绑定到不同的引用；**`const`** 限制通过某种途径修改对象。

## 0. 本讲知识框架

1. **Initialization（第 8–23 页）**：初始化形式、花括号与缩窄转换、结构化绑定。
2. **References（第 26–39 页）**：引用、值传递与引用传递、循环中的复制问题。
3. **L-values vs R-values（第 41–46 页）**：左值、右值及引用绑定限制。
4. **`const`（第 48–53 页）**：只读访问、常量引用。
5. **Compiling C++（第 54–57 页）**：`g++` 编译源文件。

---

## 1. Initialization：初始化

### 1.1 初始化 ≠ 赋值

```cpp
int a = 10;  // 初始化：创建 a 时给初值

a = 20;      // 赋值：a 已经存在，再更改其值
```

尽管都出现 `=`，但两者的语言含义不同。后面学习引用时，这个区别尤其重要：**引用必须在定义时绑定对象，后续赋值不能让它改绑其他对象。**

### 1.2 常见初始化形式

```cpp
int a = 10;   // copy-initialization
int b(10);    // direct-initialization
int c{10};    // direct-list-initialization
int d = {10}; // copy-list-initialization
```

它们在简单整数例子中得到一样的值，但对复杂类型可能匹配不同的构造函数，不能认为完全等价。

### 1.3 花括号初始化与 Narrowing Conversion（缩窄转换）

```cpp
int a = 3.9;  // 允许转换，a 得到 3（可能产生警告）
int b(3.9);   // 同样可能截断
int c{3.9};   // 编译错误：禁止该缩窄转换
```

例如：

```cpp
double temperature = 100.8;
int reading = temperature;   // 得到 100，小数部分丢失
// int reading2{temperature}; // 编译错误：阻止潜在的数据损失
```

> [!warning] 不要把 `{}` 理解为“任何情况下都完全等价且更好”
> 对具有 `std::initializer_list` 构造函数的类型，花括号与圆括号可能具有不同含义：
>
> ```cpp
> #include <vector>
> std::vector<int> a(3, 5); // 3 个元素：{5, 5, 5}
> std::vector<int> b{3, 5}; // 2 个元素：{3, 5}
> ```

### 1.4 用 `{}` 初始化结构体与标准库容器

```cpp
#include <string>
#include <utility>
#include <vector>
#include <map>

struct Student {
    std::string name;
    int id;
};

Student s{"Alice", 1001};
std::pair<int, double> p{2, 3.14};
std::vector<int> nums{1, 2, 3};
std::map<std::string, int> ages{{"Alice", 25}, {"Bob", 30}};
```

### 1.5 Structured Bindings（结构化绑定，C++17）

上一讲学过 `std::pair`：

```cpp
#include <utility>

std::pair<int, double> p{10, 3.14};
int a = p.first;
double b = p.second;
```

在 C++17 中，可直接拆成两个有名字的变量：

```cpp
auto [x, y] = p;
```

对 `std::tuple` 也可如此：

```cpp
#include <tuple>
#include <string>

std::tuple<std::string, int, double> info{"Alice", 1001, 95.0};
auto [name, id, score] = info;
```

**非常重要的三个版本：**

```cpp
auto [x, y] = p;        // 创建新对象，绑定到其元素；修改 x 不影响原来的 p
auto& [u, v] = p;       // 引用现有的 p；修改 u 会影响 p.first
const auto& [m, n] = p; // 不复制 p，且不能通过 m/n 修改它
```

> [!tip] 和上一讲的求根练习连接起来
> 你之前的 `solve()` 返回 `std::pair<std::string, std::pair<double, double>>`：
>
> ```cpp
> auto [message, roots] = solve(1, -3, 2);
> auto [x1, x2] = roots;
> ```
>
> 这比多次写 `result.second.first` 更易读。`auto [x1, x2] = roots` 也会复制 `roots`；这里的两个 `double` 很小，复制通常没问题。

---

## 2. References：引用

### 2.1 引用的概念

```cpp
int a = 10;
int& b = a; // b 引用 a

b = 20;
// a == 20, b == 20
```

**`b` 是对象 `a` 的别名，不是独立的整数副本。**

对比：

```cpp
int a = 10;
int b = a; // 复制：a 和 b 是两个对象
b = 20;      // a 仍是 10
```

与上一讲的 `using` 不同：

- `using Roots = std::pair<double, double>;`：**类型的别名**。
- `int& b = a;`：**某个对象的引用**。

### 2.2 引用必须初始化，不能重新绑定

```cpp
int a = 10;
int b = 20;
int& ref = a;

ref = b; // 相当于 a = b；并非让 ref 改为引用 b
b = 30;

std::cout << a << " " << b << " " << ref << "\n";
// 输出：20 30 20
```

> [!important] 易错点
> `ref = b` 是**通过 ref 给 a 赋值**，不是“ref 从此改为引用 b”。

另外：

```cpp
// int& r; // 错误：普通引用必须在声明时初始化
```

### 2.3 值传递（Pass by Value）

```cpp
void square(int n) {
    n *= n;
}

int x = 5;
square(x);
// x 仍然是 5
```

函数参数 `n` 是一份独立的副本；修改 `n` 不影响调用者的 `x`。

### 2.4 引用传递（Pass by Reference）

```cpp
void square(int& n) {
    n *= n;
}

int x = 5;
square(x);
// x 变为 25
```

参数 `n` 引用调用者的对象，因此修改直接作用于原对象。

### 2.5 为什么 `for (auto ...)` 不一定会修改原对象？

```cpp
#include <vector>
#include <utility>

std::vector<std::pair<int, int>> points{{1, 2}, {3, 4}};

for (auto [x, y] : points) {
    ++x;
    ++y;
}
// points 仍然为 {{1, 2}, {3, 4}}：循环里的 pair 被复制
```

要在原容器里修改：

```cpp
for (auto& [x, y] : points) {
    ++x;
    ++y;
}
// points 变成 {{2, 3}, {4, 5}}
```

只读取、不修改：

```cpp
for (const auto& [x, y] : points) {
    std::cout << x << ", " << y << "\n";
}
```

> [!note] 两层引用问题
> 即使函数签名已经写成 `void shift(Points& points)`，循环中如果写 `for (auto p : points)` 还是会复制每个元素。**函数的参数传递方式**与**循环变量的绑定方式**要分别判断。

---

## 3. L-values vs R-values：左值与右值

### 3.1 初学时怎样区分？

- **左值（lvalue）**：通常标识一个具有身份的对象或函数的表达式，如变量名 `x`。
- **右值（rvalue）**：常见的是字面量、计算结果等，如 `5`、`x + 1`。

```cpp
int x = 5;
int y = x + 1;

x = 10;  // 合法：x 可修改
// 5 = x; // 错误：5 不是可赋值的表达式
```

| 表达式 | 常见值类别 |
|---|---|
| `x`（普通变量名） | lvalue |
| `5` | prvalue（属于 rvalue） |
| `x + 1`（整数加法） | prvalue（属于 rvalue） |
| `++x`（内置前置自增） | lvalue |

> [!warning] 常见简化不完全准确
> “左值就是可以放在 `=` 左边的东西”不是严格定义，因为 `const int x = 5;` 中的 `x` **仍是左值**，但不能被赋值。也不能简单用“是否有内存地址”定义所有右值；C++ 的值类别还有 `prvalue`、`xvalue` 等细分。

### 3.2 引用绑定为什么受值类别限制？

```cpp
int x = 5;
int& a = x; // OK：非 const 左值引用绑定到 x
// int& b = 5; // 错误：不能这样绑定字面量右值
```

例如：

```cpp
void square(int& n) { n *= n; }

int num = 5;
square(num); // OK
// square(5); // 错误：5 不能绑定到 int&
```

**注意：不是所有引用都不能引用右值。** `const T&` 可绑定临时对象，`T&&` 是更进一步的右值引用（留待后续课程）。

---

## 4. `const` 和 `const T&`

### 4.1 普通常量

```cpp
const int a = 5;
// a = 10; // 编译错误
```

### 4.2 常量引用：不能通过它修改对象

```cpp
int x = 5;
const int& ref = x;

// ref = 10; // 错误：不能通过 ref 修改
x = 10;      // 正确：x 本身不是 const
// 此时 ref 读到的是 10
```

换句话说，**`const int&` 并不意味着原始对象以后绝不变化**，而是不能经由这个引用修改它。

### 4.3 为什么不能把 `const int` 绑定到 `int&`？

```cpp
const int x = 5;
// int& y = x; // 错误：会破坏 const 约束
const int& y = x; // 正确
```

### 4.4 `const T&` 也能绑定右值

```cpp
const int& a = 5;
const int& b = 2 + 3;
```

这些直接绑定产生的临时对象，其生命周期会按规则延长到引用的生命周期（具体的生命周期延长规则存在例外，不能随意推广到所有返回引用的情况）。

### 4.5 三种函数参数类型对比

| 参数写法 | 复制？ | 能否通过参数修改实参？ | 常见用途 |
|---|---|---|---|
| `void f(T x)` | 复制/构造按值参数 | 不能 | 小型值类型、需要独立副本 |
| `void f(T& x)` | 不复制被引用对象 | 能 | 需要修改调用者对象 |
| `void f(const T& x)` | 不复制被引用对象 | 不能 | 只读访问较大对象 |

例如：

```cpp
#include <vector>

void printSize(const std::vector<double>& data) {
    std::cout << data.size() << '\n';
}
```

`const std::vector<double>&` 可避免复制整个 `vector`，同时保证函数不能通过 `data` 修改它。

> [!tip] 实用经验
> 对 `int`、`double` 等小对象，按值传递通常已经很合适；不要认为所有情况下引用都比值传递更高效。

---

## 5. Compiling C++：编译并运行程序

准备 `main.cpp`：

```cpp
#include <iostream>

int main() {
    std::cout << "Hello, C++!\n";
    return 0;
}
```

在 Linux/macOS 终端：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic main.cpp -o main
./main
```

- `g++`：编译器驱动。
- `-std=c++17`：使用 C++17，支持结构化绑定。
- `-Wall -Wextra -Wpedantic`：显示更多潜在问题和警告。
- `-o main`：指定输出的可执行文件名。
- `./main`：运行程序（Windows 可能运行 `main.exe`）。

Slides 以 C++23 为例；本讲主要示例使用 C++17 即可。**旧版 ROOT/CINT 或旧 GCC 可能不支持结构化绑定。**

---

## 6. 综合例子：坐标中心与平移（我的课后 Coding 练习）

这一节是对讲义内容的实践延伸，不是 Slides 原有的示例。

```cpp
#include <iostream>
#include <vector>
#include <utility>

using Point = std::pair<double, double>;
using Points = std::vector<Point>;

Point centroid(const Points& points) {
    Point mean{0.0, 0.0};
    std::size_t n = 0;
    auto& [mx, my] = mean;

    for (const auto& [x, y] : points) {
        ++n;
        mx += (x - mx) / n;
        my += (y - my) / n;
    }
    return mean; // 空输入时约定返回 {0, 0}
}

void translate(Points& points, double dx, double dy) {
    for (auto& [x, y] : points) {
        x += dx;
        y += dy;
    }
}

void normalize(Points& points) {
    auto [cx, cy] = centroid(points);
    translate(points, -cx, -cy);
}

int main() {
    Points points{{1.0, 2.0}, {3.0, 4.0}, {-1.0, 0.0}};
    normalize(points);

    for (const auto& [x, y] : points) {
        std::cout << '(' << x << ", " << y << ")\n";
    }
}
```

预期输出：

```text
(0, 0)
(2, 2)
(-2, -2)
```

这里的增量均值公式是：

$$
\bar{x}_n = \bar{x}_{n-1} + \frac{x_n - \bar{x}_{n-1}}{n}
$$

**复习本例中的三个选择：**

- `centroid(const Points& points)`：只读取坐标，避免复制容器。
- `translate(Points& points, ...)`：必须修改原始容器。
- `for (auto& [x, y] : points)`：必须修改容器中的原始元素。

---

## 7. 自测与易错点

### Q1. `ref = b` 会重新绑定引用吗？

```cpp
int a = 10;
int b = 20;
int& ref = a;
ref = b;
b = 30;
std::cout << a << " " << b << " " << ref;
```

> [!success]- 展开答案
> 输出 `20 30 20`。`ref` 始终引用 `a`；`ref = b` 相当于 `a = b`，复制的是当时的数值 20。

### Q2. `auto [a, b]` 与 `auto& [a, b]` 有什么区别？

```cpp
std::pair<int, int> p{1, 2};
auto [a, b] = p;
auto& [x, y] = p;
a = 10;
x = 20;
```

> [!success]- 展开答案
> `p` 最终是 `{20, 2}`。`a` 修改的是副本，`x` 修改的是原对象。

### Q3. 以下哪些引用声明合法？

```cpp
int x = 5;
const int y = 10;

int& a = x;
// int& b = 5;
const int& c = y;
const int& d = 5;
```

> [!success]- 展开答案
> `a`、`c`、`d` 合法；`b` 不合法，因为非 const 左值引用不能绑定字面量右值。

### Q4. 为什么下面两次创建 `vector` 的结果不同？

```cpp
std::vector<int> a(3, 5);
std::vector<int> b{3, 5};
```

> [!success]- 展开答案
> `a == {5, 5, 5}`，`b == {3, 5}`。`()` 与 `{}` 对该类型匹配不同的构造形式。

---

## 8. 速查表

| 代码 | 含义 |
|---|---|
| `int x{5};` | 花括号初始化 |
| `auto [a, b] = p;` | 对 `p` 创建副本并拆分元素 |
| `auto& [a, b] = p;` | 绑定原对象元素，可修改 |
| `const auto& [a, b] = p;` | 不复制，且不能通过绑定修改 |
| `int& r = x;` | `r` 引用 `x` |
| `r = y;` | 将 `y` 的值赋给 `x`，不是重新绑定 |
| `void f(T x)` | 按值传参 |
| `void f(T& x)` | 按可修改引用传参 |
| `void f(const T& x)` | 按只读引用传参 |
| `int& r = 5;` | 非法的普通左值引用绑定 |
| `const int& r = 5;` | 合法，直接绑定延长临时对象生命周期 |

> [!success] 本讲最重要的四句话
> 1. **初始化**发生在对象创建时，赋值发生在对象已有之后。
> 2. **引用是对象的别名**，不会因 `ref = other` 而改绑。
> 3. **`auto` 与 `auto&` 的差别**决定是否复制、是否修改原对象。
> 4. **`const T&`** 是安全、清晰地只读访问大对象的常用接口。

