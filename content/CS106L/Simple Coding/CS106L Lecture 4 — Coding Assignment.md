---
title: "CS106L Lecture 4 — Coding Assignment (Streams)"
course: "Stanford CS106L"
lecture: 4
tags:
  - cpp
  - CS106L
  - streams
  - coding-assignment
status: completed
---

## 题目要求

要求是读取一个txt文件，内容是很多个点的坐标
```txt
1.0 2.0
3.0 4.0
-1.0 0.0
5.0 6.0
```

然后计算他们的中心，并且存储到 `results.txt` 里面
还是使用std::pair来存储一个二维坐标值
```cpp
using Point = std::pair<double, double>;
using Points = std::vector<Point>;
```

## 解题思路

### 读取点

编写一个函数`readPoints`用来打开txt文件然后读取里面的点
```cpp
Points readPoints(const std::string& filename) {
    Points points;
    std::ifstream input{ filename };
    std::string line;
    double x, y;

    if (!input) { std::cerr << "The file could not be opened you motherfucker!!!<\n"; return points; }
    while (std::getline(input, line)) {
        std::stringstream linestream{ line };
        if (linestream >> x >> y)
        {
            Point point{ x, y };
            points.push_back(point);
        }
        else std::cerr << "Data has some problem\n";
    }
    return points;
}
```
- 使用花括号初始化这个输入文件流
- 判断文件是否成功打开
- 逐行读取，如果成功读取到两个`double`类型的数据，就初始化`Point`并存入`Points`

### 计算中心

来自之前的代码，使用增量更新得到平均值然后存入Point
```cpp
Point centroid(const Points& Points) {
    Point mean{ 0.0,0.0 };
    if (Points.size() == 0) { return mean; }
    int N = 0;
    auto& [x1, y1] = mean;
    for (const auto& [x, y] : Points) {
        N++;
        x1 += 1.0 / N * (x - x1);
        y1 += 1.0 / N * (y - y1);
    }
    return mean;
}
```
使用初始化一个`Point`然后使用引用得到两个元素，在循环里面使用增量更新

### 保存结果

```cpp
void saveResult(const std::string& filename,
    const Point& center) {
    std::ofstream outf{ filename };
    const auto &[x, y] = center;
    outf << "(" << x << " , " << y <<" )" << "\n";
}
```

非常扯淡的使用`const auto &`来读取两个元素的引用然后转移到输出文件流中

## 改进点

### 三个点怎么办呢？

我的代码默认输入文件就是有两个点，如果出现了第三个点，那么我的程序还是会读取前两个点，当做没事一样过去了
假设文件包含：
```txt
1.0 2.0 999
```
你期望这是合法数据吗？
按照作业要求，每一行应该恰好包含两个坐标，所以它应该被识别为非法数据。
但你的代码会：

1. 成功读取 `1.0` 到 `x`。
2. 成功读取 `2.0` 到 `y`。
3. 不再读取 `999`。
4. 将 `(1.0, 2.0)` 保存下来。

因此，`linestream >> x >> y` **成功，只意味着前两个数字被成功提取，不意味着整行数据合法。**
这是 Streams 特别重要的一种行为。

推荐的改进
```cpp
std::istringstream linestream{line};

double x, y;

if ((linestream >> x >> y) &&
    (linestream >> std::ws).eof()) {
    points.emplace_back(x, y);
} else {
    std::cerr << "Invalid data\n";
}
```


其中
```cpp
linestream >> std::ws
```
会跳过剩下的空白字符
`.eof()`的作用是判断是否结束了，如果没结束的话就说明还有第三个数


### 文件不存在？

已经正确检查文件是否打开成功，但后面的处理存在一个问题。

假设 `points.txt` 不存在：
1. `ifstream` 打开失败。
2. `readPoints()` 输出错误信息。
3. 返回空的 `points`。
4. `centroid()` 收到空容器，返回 `{0.0, 0.0}`。
5. `saveResult()` 把 `(0, 0)` 保存到文件。
我实际运行了这个测试，确实出现了上述结果。
问题在于：**一个正常的空文件，与文件根本没有成功打开，是两种不同的情况。**
这里有两种常见设计：

- 使用返回状态，例如 `bool`，让调用者判断是否成功。
- 使用异常（Exception），在文件打开失败时抛出错误。

因为我们还没有学到异常处理，所以现在还只是非常简单的给出解决方案
```cpp
if (!input) {
    throw std::runtime_error(
        "Cannot open file: " + filename
    );
}
```


### 输出文件也要检查

计算逻辑没有问题，但需要考虑 `ofstream` 打开失败的情况。

例如：

- 输出目录不存在。
- 没有写入权限。
- 磁盘空间不足。

非常基础的优化
```cpp
std::ofstream outf{filename};

if (!outf) {
    std::cerr << "Cannot open output file!\n";
    return;
}
```



## 附加练习回顾：Stream Abstraction 与引用传递

### 1. 练习目标

原本的 `readPoints()` 函数只能从文件中读取二维坐标：

```cpp
Points readPoints(const std::string& filename);
```

本次任务希望将它改为：

```cpp
Points readPoints(std::istream& input);
```

使同一个函数既能读取文件，也能读取字符串流：

```cpp
// 从文件读取
std::ifstream file{"points.txt"};
Points p1 = readPoints(file);

// 从字符串读取
std::istringstream text{"1 2\n3 4\n"};
Points p2 = readPoints(text);
```

**核心目的：理解 Stream Abstraction（流抽象），让函数依赖统一的输入接口，而不是某一种具体的数据来源。**

### 2. 第一次尝试：错误代码

我最初的思路是：先读取文件，再将文件内容放进 `std::stringstream`，最后把这个字符串流传给解析函数。

```cpp
Points readPoints(std::stringstream stream) {
    Points points;
    double x = 0.0, y = 0.0;

    while (stream >> x >> y &&
           (stream >> std::ws).eof()) {
        points.emplace_back(x, y);
    }

    return points;
}

int main() {
    std::ifstream f{"points.txt"};
    std::stringstream tet;
    std::string s;

    while (std::getline(f, s))
        s >> tet;

    Points points = readPoints(tet);
}
```

这段代码存在三个主要问题。

### 3. 错误一：混淆了 Stream 的输入输出方向

```
s >> tet;  // 错误
```

其中：
- `s` 是 `std::string`，不是输入流。
- `tet` 是 `std::stringstream`。
- `>>` 的左侧通常应该是输入流对象。
    

如果希望将字符串写入字符串流，应该使用：

```cpp
tet << s << '\n';
```

但实际上，这道题**根本不需要把文件流转换为字符串流**。

因为 `std::ifstream` 本身就是输入流，可以直接传给接收 `std::istream&` 的函数。

> [!important] 核心理解  
> Stream 抽象的目的不是把不同来源的数据全部转换成同一种具体流类型，而是让不同流类型通过统一接口接受相同的操作。

### 4. 错误二：尝试按值传递 std::stringstream

我原本定义：

```cpp
Points readPoints(std::stringstream stream);
```

然后调用：

```cpp
std::stringstream tet;
Points points = readPoints(tet);
```

但 `std::stringstream` 不支持复制构造。
按照 Lecture 3 的知识，按值传递一个左值通常需要创建副本，因此这里会编译失败。
正确的方法是使用引用：

```cpp
Points readPoints(std::istream& input);
```

这里有两个重要变化。

**第一：使用** `&` **避免复制流对象。**

函数直接操作调用者传入的输入流。读取会推进原流的读取位置，也可能改变其状态。

**第二：使用更通用的** `std::istream` **接口。**

`std::ifstream` 和 `std::istringstream` 都具有 `std::istream` 基类接口，所以都可以传递给 `std::istream&`。

这涉及 C++ 的继承和多态，而不仅仅是 `using` 类型别名。

### 5. 错误三：在错误的位置检查 EOF

原来的循环：

```cpp
while (stream >> x >> y &&
       (stream >> std::ws).eof()) {
    points.emplace_back(x, y);
}
```

假设输入是：

```cpp
1.0 2.0
3.0 4.0
5.0 6.0
```

第一次执行：

```
stream >> x >> y;
```

可以正确读取：

```cpp
x = 1.0;
y = 2.0;
```

但后面的：

```cpp
(stream >> std::ws).eof()
```

会得到 `false`，因为整个输入流中仍然有其他坐标。

于是 `while` 条件失败，循环直接退出。

**问题在于混淆了“当前一行读取完毕”和“整个输入流读取完毕”。**

正确的做法是分成两个层次：

1. 外层：使用 `std::getline()` 按行读取整个输入流。
2. 内层：使用 `std::istringstream` 解析当前行，并检查这一行是否恰好包含两个数字。

> [!warning] EOF 的正确使用  
> `(linestream >> std::ws).eof()` 可以用于验证当前行是否还有多余的非空白内容，但不能直接放在逐点读取整个文件的循环条件中。

### 6. 改进后的完整解析函数

```cpp
Points readPoints(std::istream& input) {
    Points points;
    std::string line;

    while (std::getline(input, line)) {
        if (line.find_first_not_of(" \t\r\n")
            == std::string::npos) {
            continue;
        }

        std::istringstream linestream{line};

        double x{}, y{};

        if ((linestream >> x >> y) &&
            (linestream >> std::ws).eof()) {

            points.emplace_back(x, y);

        } else {
            std::cerr << "Invalid data: "
                      << line << '\n';
        }
    }

    return points;
}
```

现在这个函数不需要知道数据来源。

**文件输入：**

```cpp
std::ifstream file{"points.txt"};

if (!file) {
    throw std::runtime_error("Cannot open file");
}

Points points = readPoints(file);
```

**字符串输入：**

```cpp
std::istringstream text{
    "1.0 2.0\n"
    "3.0 4.0\n"
    "-1.0 0.0\n"
};

Points points = readPoints(text);
```

两种数据来源使用完全相同的解析函数。

对于实际程序，还应该在读取结束后区分正常 EOF 与底层 I/O 错误。

### 7. 进一步理解：输出流也可以使用同样的抽象

既然输入流可以使用：

```cpp
std::istream& input
```

那么输出流也可以使用：

```cpp
std::ostream& output
```

例如：

```cpp
void printPoints(std::ostream& output,
                 const Points& points) {
    for (const auto& [x, y] : points) {
        output << x << " " << y << '\n';
    }
}
```

输出到终端：

```cpp
printPoints(std::cout, points);
```

输出到文件：

```cpp
std::ofstream file{"output.txt"};

if (file) {
    printPoints(file, points);
}
```

这体现了同一个设计原则：
**函数只负责处理数据，不必关心数据来自哪里、最终输出到哪里。**

### 8. 本次练习的核心收获

|概念|我的理解|
|---|---|
|`std::istream&`|使用通用输入流接口，并避免复制流对象|
|`std::ifstream`|从文件读取数据|
|`std::istringstream`|从字符串中解析数据|
|`std::getline`|按行读取，适合逐条记录处理|
|`std::ws`|消费空白字符，可用于检查行末是否还有内容|
|`.eof()`|判断是否已经遇到输入结束，必须明确检查的是哪个流|
|Stream Abstraction|将数据处理逻辑与数据来源解耦|

> [!success] 最重要的总结  
> 我最初试图通过**转换数据来源**来复用解析函数，但真正需要做的是**抽象函数接口**。
> 
> 原来的设计：
> 
> `文件 → 字符串 → stringstream → 解析函数`
> 
> 改进后的设计：
> 
> `ifstream / istringstream / cin → istream& → 解析函数`
> 
> 这不仅简化了代码，还提高了可复用性。
> 
> **好的抽象不是让所有对象变成同一种具体类型，而是让不同对象通过共同的接口完成相同的操作。**

### 9. 自测问题

1. 为什么 `std::stringstream` 通常不能作为函数参数按值传递？
2. 为什么 `std::ifstream` 可以绑定到 `std::istream&`？
3. 为什么验证“一行恰好包含两个数字”时，应该检查行级字符串流的 EOF，而不是整个文件流的 EOF？
4. 如果希望同一个函数既能够向终端输出，又能够向文件输出，函数参数应该是什么类型？

这四个问题分别对应：**引用传递、继承与多态、输入状态管理、接口抽象**。

---

关联知识：[[CS106L_Lecture_02_Types_and_Structs|CS106L Lecture 2 — Types and Structs]] · [[CS106L_Lecture_03_Initialization_and_References|CS106L Lecture 3 — Initialization and References]]