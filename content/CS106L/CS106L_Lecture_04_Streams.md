---
title: "CS106L Lecture 4 — Streams"
aliases:
  - "CS106L L4 流与输入输出"
  - "CS106L Lecture 4"
course: "Stanford CS106L Fall 2026"
lecture: 4
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-04-Streams.pdf"
tags:
  - cpp
  - CS106L
  - Cpp17
  - streams
  - file-io
  - programming-notes
status: reviewed
---

# CS106L Lecture 4 — Streams

> [!info] 课程信息
> **课程：** Stanford CS106L · Lecture 4  
> **主题：** Streams（流与输入输出）  
> **讲义：** [2026Fall-04-Streams.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-04-Streams.pdf)（122 页）  
> **内容范围：** Slides 核心内容 + 我的二维坐标文件解析练习 + Stream Abstraction 附加题复盘。  
> **建议环境：** C++17，使用 `g++ -Wall -Wextra -Wpedantic` 编译。

> [!abstract] 一句话总结
> **Stream 为输入和输出提供统一接口。** 不论数据来自键盘、文件还是字符串，都可以通过 `std::istream` / `std::ostream` 风格的操作读取或写入；关键是**理解解析会消费哪些字符、检查每次操作的成功状态，以及让函数依赖通用接口而非具体数据源**。

## 0. 知识框架

1. **Streams 与 Abstraction（约第 10–44 页）**：统一接口、数据来源与数据处理解耦。
2. **Output Streams（约第 45–55 页）**：`std::cout`、`std::ofstream`、`<<`、输出失败。
3. **Input Streams（约第 56–90 页）**：`std::cin`、`std::ifstream`、`>>`、缓冲、格式化提取、流状态。
4. **`std::getline`（约第 92–110 页）**：按行读取、分隔符、混用 `>>` 时的换行符问题。
5. **Stringstreams（约第 111–116 页）**：`istringstream`、`ostringstream`、`stringstream`。
6. **我的练习与复盘**：从文件读取二维坐标、严格验证每行、将接口升级为 `std::istream&`。

关联课程：[[CS106L_Lecture_02_Types_and_Structs|Lecture 2：Types and Structs]] · [[CS106L_Lecture_03_Initialization_and_References|Lecture 3：Initialization & References]]

---

## 1. Streams 与 Abstraction（流与抽象）

### 1.1 从熟悉的 `std::cout` 开始

```cpp
#include <iostream>

int main() {
    int x{42};
    std::cout << "Answer: " << x << '\n';
}
```

- `std::cout`：**标准输出流对象**。
- `<<`：**stream insertion operator（流插入运算符）**。
- `"Answer: "`、`x`：依次发送到输出流中的内容。
- `\n`：换行字符。

```cpp
(std::cout << "Answer: ") << x;
```

之所以能连续使用 `<<`，是因为输出运算通常返回**当前流的引用 `std::ostream&`**，所以后一个 `<<` 仍在操作同一个流。

> [!tip] 与 Lecture 3 的引用衔接
> 前一讲学习了 `T&`：引用让函数能够操作原对象，而不需要创建副本。流的 `<<`、`>>` 返回流的引用，这也是链式写法成立的基础。

### 1.2 流是有方向的数据通道

```text
输出（output）：程序中的值 --> 由流格式化/写入 --> 终端、文件或字符串
输入（input）： 终端、文件或字符串 --> 由流读取/解析 --> 程序中的变量
```

**在文本模式下**，数值 `42` 与字符 `'4'`、`'2'` 不完全是一回事：

- `int x = 42;`：`x` 是整数对象；
- `std::cout << x;`：格式化输出时会产生数字的文本表示；
- `std::cin >> x;`：读取字符并尝试解析为整数。

流并不局限于文本，还可以进行二进制读写。本讲主要讨论**格式化文本流**。

### 1.3 Abstraction：同一套接口，不同数据去向

以下三段代码的**输出接口**非常相似：

```cpp
#include <iostream>
#include <fstream>
#include <sstream>

int x{42};

std::cout << x << '\n';            // 终端

std::ofstream file{"out.txt"};
file << x << '\n';                 // 文件

std::ostringstream text;
text << x << '\n';                 // 内存中的字符串缓冲
```

虽然数据目的地不同，但关键操作始终是 `stream << value`。

> [!important] 本讲的设计思想
> **让处理逻辑依赖统一接口，而不是某一种数据来源/去向。**
>
> 以后可以把 `std::istream&` 作为函数参数，让同一函数读取 `cin`、`ifstream`、`istringstream`；也可以把 `std::ostream&` 作为参数，统一向屏幕、文件和字符串输出。

### 1.4 常见的 Stream 类型

| 数据位置 | 输入 | 输出 | 双向 |
|---|---|---|---|
| 标准输入输出 | `std::cin`（`<iostream>`） | `std::cout`（`<iostream>`） | — |
| 文件 | `std::ifstream` | `std::ofstream` | `std::fstream` |
| 字符串 | `std::istringstream` | `std::ostringstream` | `std::stringstream` |

| 常见类型/接口 | 含义 |
|---|---|
| `std::istream` | 通用输入流类型 |
| `std::ostream` | 通用输出流类型 |
| `std::ifstream` | 从文件读取的输入流 |
| `std::ofstream` | 写入文件的输出流 |
| `std::istringstream` | 从已有字符串解析数据 |
| `std::ostringstream` | 将数据格式化到字符串 |
| `std::stringstream` | 在字符串缓冲上兼具输入和输出能力 |

`std::ifstream`、`std::istringstream` 等类型有公共的输入流基类接口，所以可以绑定到 `std::istream&`。**这属于继承提供的接口兼容，不是 `using` 类型别名。**

---

## 2. Output Streams：输出流

### 2.1 终端输出：`std::cout`、`std::cerr`

```cpp
#include <iostream>

int main() {
    int age{20};
    double height{1.75};
    std::cout << "Age: " << age << ", height: " << height << '\n';
    std::cerr << "Example error message\n";
}
```

- `cout`：标准输出，通常用于正常结果。
- `cerr`：标准错误输出，通常用于错误/诊断信息。
- `clog`：另一个标准诊断输出流，通常经过缓冲。

它们都遵循 `<<` 输出接口。实际显示到何处由运行环境及重定向设置决定。

### 2.2 `std::endl` 与 `\n`

```cpp
std::cout << "hello" << std::endl; // 输出换行，并显式刷新流
std::cout << "hello\n";            // 输出换行，不要求显式 flush
```

`std::endl` 会 flush；大量循环输出时，不必要的 flush 可能增加开销。普通换行优先考虑 `\n`，确实需要立即刷新时再用 `std::endl` / `std::flush`。

### 2.3 用 `std::ofstream` 写文件

```cpp
#include <fstream>
#include <stdexcept>

void saveNumber(const std::string& filename, int n) {
    std::ofstream out{filename};
    if (!out) {
        throw std::runtime_error("Cannot open output file: " + filename);
    }

    out << n << '\n';
    out.close(); // 显式关闭后，才能方便地检查关闭/刷新是否报告失败
    if (!out) {
        throw std::runtime_error("Cannot write output file: " + filename);
    }
}
```

> [!warning] 覆盖还是追加？
> 默认通过 `std::ofstream out{"data.txt"};` 打开文本文件通常会**截断原有内容**。若要追加：
>
> ```cpp
> std::ofstream out{"data.txt", std::ios::app};
> ```

仅检查文件是否**打开成功**还不够；写入或关闭时也可能失败。

### 2.4 Output stream 抽象：参数为什么是 `std::ostream&`？

```cpp
#include <ostream>
#include <utility>
#include <vector>

using Point = std::pair<double, double>;
using Points = std::vector<Point>;

void printPoints(std::ostream& output, const Points& points) {
    for (const auto& [x, y] : points) {
        output << x << " " << y << '\n';
    }
}
```

调用者可以决定输出位置：

```cpp
printPoints(std::cout, points);

std::ofstream file{"points-out.txt"};
if (!file) { /* 处理文件打开失败 */ }
else       { printPoints(file, points); }
```

这一函数只关心**如何格式化坐标**，不关心输出到哪里。若需要保证完整写入，调用者也应该检查文件流的写入/关闭状态。

---

## 3. Input Streams：格式化读取与输入缓冲

### 3.1 `std::cin >> value` 做了什么？

```cpp
#include <iostream>
#include <string>

int main() {
    int age{};
    std::string name;
    std::cin >> age >> name;
}
```

如果输入是：

```text
20 Alice
```

则 `age == 20`，`name == "Alice"`。

`>>` 是**格式化提取运算符**，会根据目标变量的类型解析相应的字符；它**未必消费一整行**，也不是“读入一个已经有类型的变量”。

### 3.2 输入会按需消费字符，剩余字符留给后续读取

```cpp
int x{};
std::string s;
int z{};
std::cin >> x >> s >> z;
```

输入：

```text
42 ab 4
```

三个提取依次获取 `42`、`ab`、`4`。前面尚未被提取的字符会留给后面的读取操作。

> [!note] 缓冲区的直观模型
> 可以把输入流想象成带有当前位置的字符通道：每次提取读取需要的字符，不能成功解析或暂不需要的字符可能留在后面。实际缓冲机制更复杂，但这个模型有助于理解本讲例子。

### 3.3 `>> std::string` 默认遇到空白就停止

```cpp
std::string name;
std::cin >> name;
```

输入：

```text
Alice Smith
```

结果通常只有 `name == "Alice"`，因为格式化字符串提取以空白为分隔。

**要读取整行，使用 `std::getline()`。**

### 3.4 一个反直觉的例子：把 `2.17` 先读为 `int` 再读为 `double`

```cpp
int age{};
double wage{};
std::cin >> age >> wage;
```

输入：

```text
2.17
```

过程：

1. `int` 提取读取数字前缀 `2`，遇到 `.` 停止；
2. 剩下 `.17`；
3. `double` 提取可以解析 `.17`，得到 `0.17`。

因此可能得到 `age == 2`、`wage == 0.17`。

**这和 `int age = 2.17;` 完全不同。** 后者是数值类型转换，前者是**从字符流进行两次提取**。

---

## 4. 流状态、输入失败与 EOF

### 4.1 输入流有状态

| 查询方式 | 大致含义 | 容易混淆的地方 |
|---|---|---|
| `good()` | 当前未设置错误状态位 | 并不承诺下一次读取必成功 |
| `fail()` | 设置了 `failbit` 或 `badbit` | 格式不匹配时常见 |
| `eof()` | 已遇到输入末尾（`eofbit`） | 不是“读取前先判断还有没有数据” |
| `bad()` | 严重的输入/流缓冲错误 | 通常需要中断处理 |

```cpp
int x{};
if (std::cin >> x) {
    std::cout << "Read: " << x << '\n';
} else {
    std::cerr << "Cannot read an integer\n";
}
```

这里 `std::cin >> x` 的结果是流的引用，流能够转换为用于条件判断的布尔值，所以可以直接放进 `if`。

> [!warning] 输入失败后不应使用失败的解析结果
> 如果输入的是 `hello`，整数提取会失败并设置失败状态。不要继续把目标变量当成已经成功获得的有效数据；必须先检查流。

### 4.2 正确的循环：`while (input >> value)`

```cpp
#include <fstream>
#include <iostream>

int main() {
    std::ifstream input{"numbers.txt"};
    if (!input) {
        std::cerr << "Cannot open numbers.txt\n";
        return 1;
    }

    int value{};
    while (input >> value) {
        std::cout << value << '\n';
    }
}
```

每次循环都**先尝试提取，再决定是否处理**。遇到 EOF 或解析失败，都会停止。

### 4.3 为什么不推荐 `while (!input.eof())`？

错误示例：

```cpp
while (!input.eof()) {
    input >> value;
    std::cout << value << '\n';
}
```

`eofbit` 通常要等某次读取尝试发现没有更多输入时才会设置。代码可能在提取失败后仍执行循环体，使用上一次的旧值；遇到格式错误也未处理好。

正确原则：

> [!important]
> **判断一次读取是否成功，比提前预测是否已经到文件结尾更可靠。**
>
> ```cpp
> while (input >> value) {
>     // 只处理本轮成功读取的值
> }
> ```

### 4.4 `eof()` 与 `fail()` 不是互斥的

当刚读到文件末尾时，流可能设置 `eofbit`，而某些进一步的提取又设置 `failbit`。所以它们可能同时为真。

尤其是：

```cpp
std::istringstream ss{"1 2"};
int x{}, y{};
ss >> x >> y;
(ss >> std::ws).eof();
```

即使 `std::ws` 操作中出现了状态变化，**检查 `.eof()` 本身仍是检查 EOF 标志**。这解释了为何后文单行验证可以使用 `(linestream >> std::ws).eof()`。

### 4.5 错误状态恢复（延伸）

如果要重新尝试读取，一般需要先清除失败标志，再根据格式决定丢弃多少输入：

```cpp
#include <limits>

std::cin.clear();
std::cin.ignore(std::numeric_limits<std::streamsize>::max(), '\n');
```

但并非所有错误都适合“清除后继续”，如底层 I/O 损坏等。只有当恢复策略明确时，才这样处理。

---

## 5. `std::getline()`：为什么要按行读取？

### 5.1 `>>` 与 `getline` 的区别

```cpp
std::string name;
std::cin >> name;               // 默认只取到第一个空白之前
std::getline(std::cin, name);  // 读取直到换行
```

`std::getline` 读取到分隔符为止（默认 `\n`），**消费分隔符但不把它放入字符串**。

```cpp
std::string first;
std::getline(std::cin, first, ','); // 用逗号作为分隔符
```

它可用于解析类似：

```text
Alice,20,Physics
```

但 `getline` 产生的是字符串，若需要整数还要做进一步解析。

### 5.2 混用 `>>` 和 `getline`：残留的换行符

```cpp
int age{};
std::string name;

std::cin >> age;
std::getline(std::cin, name);
```

如果输入是：

```text
20
Alice Smith
```

`>> age` 消费 `20`，通常留下该行末尾的 `\n`；紧接着 `getline` 看到换行符便结束，得到空字符串。

可以在确认前一次提取成功之后，先清空当前行剩余内容：

```cpp
#include <limits>

if (std::cin >> age) {
    std::cin.ignore(std::numeric_limits<std::streamsize>::max(), '\n');
    std::getline(std::cin, name);
}
```

另一个简洁方式：

```cpp
std::getline(std::cin >> std::ws, name);
```

**区别：** `std::ws` 会跳过所有开头空白，不只换行符，因此会丢失本应保留的行首空格，也不适合需要保留空行的场景。

### 5.3 为什么按行读取有利于数据校验？

如果每行应该恰好有两列坐标：

```text
1.0 2.0
3.0 4.0
```

可以先把输入分割为每条独立记录，再用字符串流解析该记录。这有助于：

- 判断**哪一行**有问题；
- 拒绝多余的第三列；
- 选择跳过空行、非法行还是直接停止；
- 不至于把上一行的残留字符误当成下一条记录。

---

## 6. Stringstreams：字符串也是数据源

### 6.1 `std::istringstream`：字符串 → 值

```cpp
#include <iostream>
#include <sstream>

int main() {
    std::istringstream input{"10 20 30"};
    int a{}, b{}, c{};

    if (input >> a >> b >> c) {
        std::cout << a + b + c << '\n'; // 60
    }
}
```

可以把一个已经存在的字符串当作输入流来解析，而不必自己手动查找分隔符。

### 6.2 `std::ostringstream`：值 → 字符串

```cpp
#include <sstream>
#include <string>

std::ostringstream output;
output << "x = " << 10 << ", y = " << 3.14;

std::string result = output.str();
// "x = 10, y = 3.14"
```

`str()` 取得当前字符内容。

### 6.3 `std::stringstream`：可读也可写

```cpp
std::stringstream ss;
ss << "12 3.5";
int x{};
double y{};
ss >> x >> y;
```

可以在字符串缓冲上执行输入与输出，但读写状态和位置需要注意；对本讲的**只读解析**场景，`std::istringstream` 更能表达意图。

### 6.4 `>>` 的成功不代表“这一行完全合法”

```cpp
std::istringstream line{"1.0 2.0 EXTRA"};
double x{}, y{};

if (line >> x >> y) {
    // 这里确实成功读出了两个数！
    // 但 EXTRA 还留在流里。
}
```

如果数据格式要求**每行恰好两个数字**，就还要检查没有多余的非空白字符：

```cpp
std::istringstream line{"1.0 2.0   "};
double x{}, y{};

if ((line >> x >> y) && (line >> std::ws).eof()) {
    // 两个数字合法，之后只剩空白/到达行尾
}
```

| 一行内容 | 是否接受（本练习的格式） |
|---|---|
| `1.0 2.0` | ✅ |
| `1.0 2.0   ` | ✅ |
| `1.0` | ❌ 缺少第二列 |
| `1.0 2.0 999` | ❌ 存在多余第三列 |
| `1.0 2.0 xyz` | ❌ 存在多余内容 |

> [!note] 精度与格式补充
> `std::ws` 的用途是消耗**空白字符**，不是检验数字是否有意义。例如 NaN、Infinity 是否允许、是否支持注释、是否接受 CSV 逗号等，必须在应用格式要求中另行定义。

---

## 7. 综合练习：读取二维坐标文件并计算中心

### 7.1 任务要求

文件 `points.txt`：

```text
1.0 2.0
3.0 4.0
-1.0 0.0
5.0 6.0
```

要求：

1. 用 `ifstream` 打开文件并检查是否成功；
2. 用 `getline` 逐行读取；
3. 用 `istringstream` 验证一行恰好包含两个 `double`；
4. 存入 `std::vector<std::pair<double, double>>`；
5. 复用之前完成的 `centroid()`；
6. 用 `ofstream` 写出中心；
7. 对非法行报告错误，可约定跳过。

数学期望：

$$
\bar{x}=\frac{1+3-1+5}{4}=2,\qquad
\bar{y}=\frac{2+4+0+6}{4}=3.
$$

输出应为 `(2, 3)`。

### 7.2 我写的 centroid：Incremental Mean（增量均值）

```cpp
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
    return mean;
}
```

这里继续使用之前强化学习 / 多臂老虎机中见过的增量平均值公式：

$$
\bar{x}_n = \bar{x}_{n-1} + \frac{x_n-\bar{x}_{n-1}}{n}.
$$

- `const Points&`：避免复制整个容器，并禁止函数通过该引用修改元素。
- `const auto& [x,y]`：只读访问当前点，避免复制 `pair`。
- `auto& [mx,my]`：直接引用 `mean` 的两个字段，修改它们就会更新 `mean`。
- 对空容器返回 `(0, 0)` 是**这次练习约定**，不代表真实数据分析里空样本的均值数学上等于零。

### 7.3 我的第一版问题：只读到两个值就立即接受

```cpp
if (linestream >> x >> y) {
    points.push_back({x, y});
}
```

问题：`"1.0 2.0 999"` 会被误认为合法，因为前两个数字提取成功，而第三个数字被忽略。

改进：

```cpp
if ((linestream >> x >> y) &&
    (linestream >> std::ws).eof()) {
    points.emplace_back(x, y);
}
```

它检查的是**当前这一行**已经读尽，而不是整个文件都读尽。

### 7.4 文件打开失败与空文件不能混为一谈

如果文件不存在，以下设计会隐藏问题：

```cpp
if (!input) {
    std::cerr << "Cannot open file\n";
    return Points{};
}
```

因为调用者无法区分“文件里恰好没有点”与“根本没读到文件”，可能把 `(0,0)` 保存为正常结果。

更明确的设计之一：

```cpp
if (!input) {
    throw std::runtime_error("Cannot open input file: " + filename);
}
```

由 `main()` 捕获错误并决定是否退出。也可以采用布尔返回状态、`std::optional` 等设计，但不应悄悄将失败当成成功。

---

## 8. 我的附加题复盘：Stream Abstraction

> [!question] 题目
> 把 `Points readPoints(const std::string& filename)` 改成 **`Points readPoints(std::istream& input)`**。要求同一个函数既能解析 `std::ifstream`，又能解析 `std::istringstream`。

### 8.1 我第一次的思路

我试图把文件内容先搬到 `std::stringstream`，再把这个流交给解析函数：

```cpp
Points readPoints(std::stringstream stream) {
    Points points;
    double x = 0.0, y = 0.0;
    while (stream >> x >> y && (stream >> std::ws).eof()) {
        points.emplace_back(x, y);
    }
    return points;
}

int main() {
    std::ifstream f{"points.txt"};
    std::stringstream tet;
    std::string s;

    while (std::getline(f, s)) {
        s >> tet; // 错误
    }

    Points points = readPoints(tet);
}
```

它暴露了**三个不同层次的问题**。

### 8.2 错误一：`s >> tet` 混淆输入和输出方向

```cpp
s >> tet; // 错误：s 是 std::string，不是输入流
```

如果真要把 `s` 写进字符串流，语法应是：

```cpp
tet << s << '\n';
```

但这一步根本是多余的。`ifstream` 本身已经可以作为通用输入流使用。

### 8.3 错误二：`std::stringstream` 不能从左值按值复制

```cpp
Points readPoints(std::stringstream stream); // 按值接收
std::stringstream tet;
readPoints(tet); // 试图复制 tet：编译错误
```

C++ 标准流对象通常不能复制。应传引用：

```cpp
Points readPoints(std::istream& input);
```

**这里不是把 `stringstream` 改名为 `istream`。** 不同具体输入流类型可以转换到公共基类的引用接口；它与 Lecture 2 的 `using` 类型别名是两件不同的事。

### 8.4 错误三：把整个流的 EOF 当成当前一行的 EOF

```cpp
while (stream >> x >> y && (stream >> std::ws).eof()) {
    points.emplace_back(x, y);
}
```

读到第一组 `1.0 2.0` 后，输入流仍有下一组 `3.0 4.0`，因此 `.eof()` 为假，循环直接停止，甚至一个点都没有存进去。

**正确的分层方式：**

```text
std::istream& input（整个输入源）
    |
    | std::getline(input, line) —— 每次取一行
    v
std::istringstream linestream{line}（只负责这一行）
    |
    | x、y 提取 + 行末 EOF 验证
    v
points.emplace_back(x, y)
```

### 8.5 正确接口与推荐实现

```cpp
Points readPoints(std::istream& input) {
    Points points;
    std::string line;
    std::size_t lineNumber = 0;

    while (std::getline(input, line)) {
        ++lineNumber;
        if (line.find_first_not_of(" \t\r\n") == std::string::npos) {
            continue;  // 跳过空白行
        }

        std::istringstream row{line};
        double x{}, y{};

        if ((row >> x >> y) && (row >> std::ws).eof()) {
            points.emplace_back(x, y);
        } else {
            std::cerr << "Invalid line " << lineNumber
                      << ": " << line << '\n';
        }
    }

    if (input.bad()) {
        throw std::runtime_error("Input stream read error");
    }

    return points;
}
```

**文件来源：**

```cpp
std::ifstream file{"points.txt"};
if (!file) throw std::runtime_error("Cannot open points.txt");
Points a = readPoints(file);
```

**字符串来源：**

```cpp
std::istringstream text{
    "1.0 2.0\n"
    "3.0 4.0\n"
    "-1.0 0.0\n"
};
Points b = readPoints(text);
```

这两种调用共享**同一个解析函数**，并且没有复制整个文件到新的字符串流。

> [!success] 这道题我真正学到的东西
> 我最初试图通过**转换数据来源**让代码能够复用；正确方法是**抽象函数接口**：
>
> `ifstream / istringstream / cin → std::istream& → readPoints()`
>
> **好的抽象不是要求所有对象成为同一种具体类型，而是让它们通过共同接口接受相同的操作。**

### 8.6 类似思想：Output Stream Abstraction

```cpp
void printPoints(std::ostream& output, const Points& points) {
    for (const auto& [x, y] : points) {
        output << x << " " << y << '\n';
    }
}
```

可以：

```cpp
printPoints(std::cout, points);

std::ofstream file{"output.txt"};
if (file) printPoints(file, points);
```

输入抽象与输出抽象是一套思想的两个方向。

---

## 9. 可独立编译的综合示例

下面是把**读取、解析、均值计算、保存结果、异常处理**串起来的一份版本。直接复制到 `main.cpp`，准备好 `points.txt` 即可运行。

```cpp
#include <iostream>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>
#include <utility>
#include <stdexcept>
#include <cstddef>

using Point = std::pair<double, double>;
using Points = std::vector<Point>;

Point centroid(const Points& points) {
    Point mean{0.0, 0.0};
    auto& [mx, my] = mean;
    std::size_t count = 0;

    for (const auto& [x, y] : points) {
        ++count;
        mx += (x - mx) / count;
        my += (y - my) / count;
    }
    return mean; // 空容器按本练习约定返回 (0,0)
}

Points readPoints(std::istream& input) {
    Points points;
    std::string line;
    std::size_t lineNo = 0;

    while (std::getline(input, line)) {
        ++lineNo;
        if (line.find_first_not_of(" \t\r\n") == std::string::npos) {
            continue;
        }

        std::istringstream row{line};
        double x{}, y{};
        if ((row >> x >> y) && (row >> std::ws).eof()) {
            points.emplace_back(x, y);
        } else {
            std::cerr << "Skip invalid line " << lineNo
                      << ": " << line << '\n';
        }
    }

    if (input.bad()) {
        throw std::runtime_error("Input stream failure");
    }
    return points;
}

void saveResult(const std::string& filename, const Point& center) {
    std::ofstream out{filename};
    if (!out) {
        throw std::runtime_error("Cannot open output file: " + filename);
    }
    const auto& [x, y] = center;
    out << "(" << x << ", " << y << ")\n";
    out.close();
    if (!out) {
        throw std::runtime_error("Cannot write output file: " + filename);
    }
}

int main() {
    try {
        std::ifstream file{"points.txt"};
        if (!file) {
            throw std::runtime_error("Cannot open points.txt");
        }

        Points points = readPoints(file);
        if (points.empty()) {
            std::cerr << "No valid points; nothing to save.\n";
            return 1;
        }

        Point center = centroid(points);
        saveResult("result.txt", center);
        std::cout << "Processed " << points.size() << " points.\n";
    } catch (const std::exception& e) {
        std::cerr << "Error: " << e.what() << '\n';
        return 1;
    }
    return 0;
}
```

编译运行：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic main.cpp -o main
./main
cat result.txt
```

输入 `points.txt`：

```text
1.0 2.0
3.0 4.0
-1.0 0.0
5.0 6.0
```

预期 `result.txt`：

```text
(2, 3)
```

> [!note] 这是教学用途的错误处理策略
> 上面会**跳过非法行**、在全都没有有效点时退出；也可以选择“一行有错就立刻抛异常”。不同业务需要不同策略。实际科学数据处理还可能要求校验 NaN/Inf、数值范围、单位和精度。

---

## 10. 自测与练习

### 10.1 概念题

1. `std::cout << x << y;` 为什么可以连续使用两次 `<<`？
2. `std::cin >> name` 与 `std::getline(std::cin, name)` 的行为差别是什么？
3. 为什么 `while (!input.eof())` 容易出现重复处理或处理失败数据的问题？
4. 什么情况下 `(linestream >> std::ws).eof()` 可以用于验证输入？为什么不能在读取**整个多行文件**的逐点循环中这样检查？
5. 为什么 `std::stringstream` 不能作为左值实参被复制传入 `readPoints(std::stringstream stream)`？
6. `std::ifstream` 与 `std::istringstream` 为什么都可以传给 `std::istream&`？这与 `using` 类型别名有什么不同？

<details>
<summary>展开参考答案</summary>

1. `operator<<` 通常返回 `std::ostream&`，使后续 `<<` 继续作用于同一流。
2. `>> string` 通常读取到空白处；`getline` 读取到指定分隔符（默认换行），并消费但不保存分隔符。
3. EOF 通常在试图读取超过末尾后才被检测到；循环体可能在提取失败后仍处理旧数据，应将提取操作放进条件。
4. 当每行格式要求“恰好两列数字”时，先用 `getline` 得到当前行，再用 `istringstream` 验证该行末尾只剩空白。不能要求整个文件在第一个点后就 EOF。
5. 流对象通常不可复制；按值传递左值需要复制。应改为引用，并用更通用的 `std::istream&`。
6. 它们都提供 `std::istream` 基类接口，存在继承带来的引用兼容；`using` 只是给相同类型再取一个名称。

</details>

### 10.2 小型 Coding Challenges

- [x] 使用 `std::ifstream` 读取二维坐标。
- [x] 用 `std::istringstream` 解析两列 `double`。
- [x] 检查行尾多余的第三列。
- [x] 使用 `std::ofstream` 保存坐标中心。
- [x] 将 `readPoints(filename)` 重构为 `readPoints(std::istream&)`（已理解并复盘）。
- [x] 让 `printPoints(std::ostream&, const Points&)` 既能输出到终端，也能输出到文件。
- [x] 增加“遇到非法行立即停止”与“跳过非法行”两个可选策略。
- [x] 给 `readPoints` 增加行号与更明确的错误提示。

---

## 11. 速查表

| 需求 | 推荐写法 | 注意 |
|---|---|---|
| 输出到终端 | `std::cout << value` | `<<` 是输出 |
| 输出错误 | `std::cerr << message` | 诊断信息与正常输出分离 |
| 写文件 | `std::ofstream out{"a.txt"}` | 默认通常覆盖已有内容；检查打开和写入 |
| 文件追加 | `std::ofstream out{"a.txt", std::ios::app}` | 在末尾添加 |
| 读文件 | `std::ifstream in{"a.txt"}` | 先检查打开成功 |
| 读取一个数 | `if (in >> value)` | 直接验证提取状态 |
| 连续读取数 | `while (in >> value)` | 避免 `while (!in.eof())` |
| 按行读取 | `while (std::getline(in, line))` | 分隔符会被消费 |
| 从字符串读 | `std::istringstream in{line}` | 适合逐行解析 |
| 向字符串写 | `std::ostringstream out; out << x;` | 用 `out.str()` 获取文本 |
| 忽略空白 | `in >> std::ws` | 会消费所有连续空白 |
| 检查整行读尽 | `(row >> std::ws).eof()` | 先成功读到预期字段；检查当前行的流 |
| 通用读接口 | `std::istream&` | 可绑定兼容的输入流，避免复制 |
| 通用写接口 | `std::ostream&` | 可向不同输出位置写入 |
| 只读大对象参数 | `const T&` | 延续 Lecture 3 的 const 引用原则 |

> [!success] 最终记忆卡片
> **① `<<` 写，`>>` 读。  
> ② 先尝试读取，再决定是否处理。  
> ③ `getline` 分行，`istringstream` 解析每行。  
> ④ `std::istream&` / `std::ostream&` 使接口独立于具体数据来源和去向。**

学习顺序：[[CS106L_Lecture_02_Types_and_Structs|Lecture 2]] → [[CS106L_Lecture_03_Initialization_and_References|Lecture 3]] → **Lecture 4（本篇）**。
