---
title: "CS106L Lecture 6 — Iterators and Pointers"
aliases:
  - "CS106L L6 迭代器与指针"
  - "CS106L Lecture 6"
course: "Stanford CS106L Fall 2026"
lecture: 6
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-06-Iterators.pdf"
tags:
  - cpp
  - CS106L
  - Cpp17
  - iterators
  - pointers
  - stl
  - iterator-invalidation
  - programming-notes
status: reviewed
---

# CS106L Lecture 6 — Iterators and Pointers

> [!info] 课程信息
> **课程：** Stanford CS106L · Lecture 6 · Fall 2026  
> **主题：** Iterators and Pointers（迭代器与指针）  
> **讲义：** [2026Fall-06-Iterators.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-06-Iterators.pdf)（91 页）  
> **范围：** 讲义核心内容 + 我完成的 7 道练习 + 错误复盘 + 迭代器失效与复杂度延伸。  
> **代码标准：** **C++17**；本笔记附可独立编译的练习参考实现与 `assert` 测试。

> [!abstract] 一句话总结
> **迭代器把“如何遍历容器”抽象成统一接口；指针把“如何通过地址访问对象”表达出来。容器操作可能让旧迭代器失效，判断代码是否正确必须同时考虑遍历边界、对象生命周期和容器自身的规则。**

前置笔记：[[CS106L_Lecture_05_Containers|Lecture 5：Containers]] · [[CS106L_Lecture_04_Streams|Lecture 4：Streams]] · [[CS106L_Lecture_03_Initialization_and_References|Lecture 3：Initialization & References]]

---

## 0. 知识地图与讲义页码

| 模块 | 讲义页面（约） | 核心问题 |
|---|---|---|
| STL 复习与 Iterator Basics | 8–43 | `begin()`、`end()`、`*it`、`++it` 如何构成统一遍历？ |
| Iterator Categories | 44–64 | 为什么 `vector` 支持 `it + 5`，`map` 却不支持？ |
| Pointers and Memory | 65–75 | 地址、指针、解引用与引用是什么关系？ |
| Pointer Arithmetic 与 Iterators | 76–86 | `ptr + 1` 为什么跳过一个完整的元素？ |
| Recap / Classes 预告 | 89–91 | 从迭代器抽象衔接下一讲 Classes |
| 个人练习拓展 | 本笔记第 7–11 节 | `erase()`、迭代器失效、摊还复杂度、泛型函数 |

> [!note] 讲义与拓展的界限
> 迭代器、类别、指针、地址和指针算术是 Lecture 6 的主讲内容；`vector/map/list::erase()` 的失效规则、摊还分析和第 4–7 题是我们后续练习中的拓展。把它们放在一起，是因为这些问题实际检验了能否正确使用迭代器。

---

## 1. Iterator Basics：为什么需要迭代器？

### 1.1 不能把 `vector` 的整数下标照搬到 `set`

```cpp
std::vector<int> v{1, 2, 3, 4};
for (std::size_t i = 0; i < v.size(); ++i) {
    std::cout << v[i] << ' ';
}
```

`vector` 支持随机访问；而 `set` 的内部通常是平衡搜索树，**没有** `set[i]` 这种“第 i 个元素”的索引操作。

统一解法：**迭代器（Iterator）表示遍历位置**，不要求容器内部真的以数组下标组织元素。

```cpp
std::set<int> s{4, 1, 3, 2};
for (auto it = s.begin(); it != s.end(); ++it) {
    std::cout << *it << ' ';
}
// 1 2 3 4
```

### 1.2 最基本的四个接口

```cpp
auto it = container.begin(); // 起始位置
it != container.end();       // 是否尚未到结束位置
*it;                         // 解引用，访问当前位置元素
++it;                        // 移动到下一位置
```

| 写法 | 意义 | 注意 |
|---|---|---|
| `begin()` | 指向第一个元素；空容器时等于 `end()` | 容器不同，迭代器具体类型不同 |
| `end()` | **尾后位置（past-the-end）** | 不是最后一个元素，不能解引用 |
| `*it` | 访问当前位置的元素 | 必须确保 `it` 有效、可解引用 |
| `++it` | 移到下一位置 | 不能对尾后迭代器继续递增 |
| `it == other` | 判断迭代位置是否相同 | 应当比较兼容、处于允许比较域的迭代器 |

### 1.3 半开区间 `[begin(), end())`

```text
vector:   [10] [20] [30] [40]  | end()
           ^                    ^
        begin()              尾后位置
```

`[first, last)` 左闭右开：访问 `first`，直到到达但**不访问** `last`。

```cpp
std::vector<int> v{10, 20, 30, 40};
for (auto it = v.begin(); it != v.end(); ++it) {
    std::cout << *it << '\n';
}
```

- `v.end()` 不是 `40` 所在位置；`*v.end()` 是未定义行为（UB）。
- 空容器满足 `v.begin() == v.end()`，循环自然不会执行。
- 对 `vector`，`v.begin() + v.size() == v.end()`；尾后位置可以形成，**不能解引用**。

> [!warning] 边界原则
> 要区分“**形成尾后迭代器**”与“**解引用尾后迭代器**”。前者合法；后者 UB。还不能任意越过 `begin()` 或 `end()` 继续移动。

### 1.4 为什么常写 `++it` 而不是 `it++`？

```cpp
++it; // 前置：移动后，产生移动后的迭代器
it++; // 后置：产生移动前的旧迭代器值，然后移动
```

迭代器可能是复杂对象，后置操作在语义上可能产生旧值副本。只为了前进时，**优先写 `++it`**；现代优化编译器不一定会使两者有可测的性能差异。

### 1.5 `auto`、`auto&`、`const auto&` 与 Range-based for

```cpp
std::vector<int> v{1, 2, 3};
auto it = v.begin();

auto copy = *it;       // 获得一个值的副本
const auto& read = *it; // 绑定只读引用
auto& ref = *it;       // 绑定可修改的引用
ref = 100;             // v[0] 变成 100
```

`for (const auto& x : v)` 在概念上使用 `begin/end` 取到范围并逐个解引用（语言规则还处理数组等特殊情况）。

```cpp
for (const auto& x : v) { /* ... */ }

// 理解为近似的：
for (auto iter = v.begin(); iter != v.end(); ++iter) {
    const auto& x = *iter;
    /* ... */
}
```

> [!important] `map` 元素的类型不是随便可改的 `pair<Key, Value>`
> `std::map<int,int>` 的元素类型是 `std::pair<const int,int>`：**Key 不能通过迭代器修改，Value 可以**。
>
> ```cpp
> std::map<int, int> m{{1, 2}};
> auto it = m.begin();
> it->second = 99; // 合法
> // it->first = 7; // 编译失败：Key 是 const
> ```

---

## 2. Iterator Categories：不同迭代器的能力不同

讲义介绍五种经典迭代器类别：**Input、Output、Forward、Bidirectional、Random Access**。它们不是“五种容器”，而是算法能够要求迭代器提供的不同操作能力。

| 类别 | 关键能力 | 典型示例 |
|---|---|---|
| Input | 读取与单向推进，可为单遍遍历 | `std::istream_iterator<int>` |
| Output | 写入与单向推进 | `std::ostream_iterator<int>` |
| Forward | 读取、前进、**多遍遍历保证** | `unordered_set` 的迭代器 |
| Bidirectional | 在 Forward 上增加 `--it` | `map`、`set`、`list` |
| Random Access | 在双向基础上增加 `it+n`、`it[n]`、迭代器差值和顺序比较 | `vector`、`deque`、`array` |

**两个不能混淆的维度：**

1. **位置移动能力**：能否 `--it`，能否 `it + n`。
2. **元素可修改性**：`*it = value` 是否合法，还取决于 `const_iterator`、容器元素和代理引用等类型。`set` 不允许修改其 Key。

### 2.1 Forward：多遍遍历保证

```cpp
std::unordered_set<int> s{1, 2, 3};
auto a = s.begin();
auto b = a;
++a; // 不意味着 b 也移动
```

输入流迭代器则可能消费输入数据，不保证像常规容器一样可独立多次遍历。

### 2.2 Bidirectional：可反向移动，但必须检查边界

```cpp
std::set<int> s{10, 20, 30};
auto it = s.end();
--it;                 // 非空 set：合法，指向 30
std::cout << *it;
```

但是：

```cpp
// auto it = s.begin();
// --it; // UB：在 begin() 之前继续递减
```

### 2.3 Random Access：可直接跳转位置

```cpp
std::vector<int> v{10, 20, 30, 40};
auto it = v.begin();
std::cout << *(it + 2); // 30
std::cout << it[2];     // 30
```

但 `std::map` 不支持 `it + 2`；它支持 `++it`、`--it`，不支持随机访问。

### 2.4 迭代器类别决定算法能否调用

```cpp
#include <algorithm>

std::vector<int> v{3, 1, 2};
std::sort(v.begin(), v.end()); // OK：Random Access

std::set<int> s{3, 1, 2};
// std::sort(s.begin(), s.end()); // 编译失败
```

`std::sort()` 要求随机访问迭代器；`set` 只有双向迭代器，而且本来就维护 Key 的排序顺序。

`std::find(first,last,target)` 的要求低得多，能应用于多种容器的迭代器范围。

> [!tip] 和 Lecture 4 的 Streams 连接
> `readPoints(std::istream& input)` 让读入逻辑不依赖具体文件来源；算法接收 `[first,last)` 迭代器范围，让遍历逻辑不依赖具体容器。都是**面向统一接口编程**。

---

## 3. Pointers and Memory：指针、引用和地址

### 3.1 变量占据内存空间

对象通常有地址和表示。示意如下：

```text
地址             内容（示意）
0x1000           [ 106 的一部分 ]
0x1001           [ 106 的一部分 ]
0x1002           [ 106 的一部分 ]
0x1003           [ 106 的一部分 ]
```

C++ 里 `sizeof(int)` 的值由平台决定，**不保证 `int` 永远等于 4 字节**；讲义示意的是常见 32-bit `int` 场景。

### 3.2 `&x` 取地址；`int*` 表示指针；`*p` 解引用

```cpp
int x = 106;
int* p = &x;          // p 保存 x 的地址
std::cout << x;       // 106
std::cout << *p;      // 106：读取该地址上的 int
*p = 200;             // 修改 x
std::cout << x;       // 200
```

| 语法 | 含义 |
|---|---|
| `int* p` | 定义指向 `int` 的指针变量 |
| `&x` | 获取对象 `x` 的地址 |
| `*p` | 访问 `p` 所指对象（解引用） |
| `int& ref = x` | 定义 `x` 的引用/别名 |
| `p->member` | 通过指针访问成员，等价于 `(*p).member` |

`int* p = nullptr;` 表示不指向对象；对 `nullptr` 解引用是 UB。

### 3.3 Reference 和 Pointer 不是同一个概念

```cpp
int a = 10, b = 20;
int& ref = a;
int* p = &a;

ref = b; // a 变成 20；ref 仍引用 a
p = &b; // p 改为指向 b
*p = 50; // b 变成 50
```

- 普通引用初始化后不重新绑定；表达式中使用引用时，它表现得像所引用的对象。
- 指针自己是一个存储地址的对象，通常可以重新赋值指向其他地址。
- **`++ref` 是合法的**（若引用非 const 整数），含义是让引用的整数值加 1，不是移动引用到相邻元素。
- 无论引用还是指针，都不能安全访问已经结束生命周期的对象。

### 3.4 `->` 成员访问

```cpp
struct Point { double x; double y; };
Point point{1.0, 2.0};
Point* p = &point;
std::cout << (*p).x; // 1
std::cout << p->x;   // 1

std::vector<Point> points{{1.0, 2.0}, {3.0, 4.0}};
auto it = points.begin();
std::cout << it->x; // 1
```

---

## 4. Pointer Arithmetic：为什么 `ptr + 1` 是下一个 int？

`vector` 的元素连续存储，`std::vector<int>::data()` 可以获取底层存储区域首元素的指针。

```cpp
std::vector<int> v{1, 2, 3, 4, 5};
int* ptr = v.data();

std::cout << *ptr << ' '; // 1
ptr += 1;
std::cout << *ptr << ' '; // 2
++ptr;
std::cout << *ptr << ' '; // 3
ptr += 2;
std::cout << *ptr;        // 5
```

指针算术按**所指元素的大小**移动，而不是总按一个字节移动：`int* + 1` 跳过一个 `int`，`double* + 1` 跳过一个 `double`。

**严格限制：** 只能在允许的同一数组/连续元素范围内执行指针算术，最多形成尾后位置；不能越界解引用。`v.data()` 在空 `vector` 上可以调用，但不能解引用所得指针。

```cpp
// vector 随机访问迭代器看起来也很像指针：
auto it = v.begin();
std::cout << *(it + 2); // 3
```

**相似接口 ≠ 相同类型**：`map` 迭代器是树节点位置的抽象，并不等于 `int*`。

---

## 5. 我完成的基础练习（Exercise 1–3）

### 5.1 Exercise 1 — `containsValue()`：正确

我的原始写法：

```cpp
bool containsValue(const std::vector<int>& values, int target) {
    for (auto it = values.begin(); it != values.end(); it++) {
        if (*it == target) return true;
    }
    return false;
}
```

✅ **逻辑正确**；空容器直接返回 `false`。`it++` 可以按惯例换成 `++it`（不是必须修复的错误）。

- 时间：最坏 $O(n)$。
- 额外空间：$O(1)$。
- 即使将参数改为 `const std::set<int>&`，这个迭代器循环仍然适用；但 `set::find` 可以利用树结构进行 $O(\log n)$ 的专属查找。

### 5.2 Exercise 2 — `printReverse()`：从危险的后置递减到正确写法

**最初的写法：**

```cpp
for (auto it = values.end(); it-- != values.begin();) {
    std::cout << it->first << ' ' << it->second << '\n';
}
```

> [!danger] 隐蔽的 UB
> `it--` **先产生递减前的旧值用于比较，但仍会递减 `it`**。最后一次条件判断时，`it == begin()`，仍尝试 `it--`，越过 `begin()`，造成 UB；空容器也有问题。输出看上去正确不等于合法。

**我修正后的写法（完全正确）：**

```cpp
void printReverse(const std::map<std::string, int>& values) {
    auto it = values.end();
    while (it != values.begin()) {
        --it; // 检查之后再递减
        std::cout << it->first << ' ' << it->second << '\n';
    }
}
```

- 空容器：`begin() == end()`，循环不执行。
- 时间：$O(n)$；额外空间：$O(1)$。
- 用反向迭代器还可写成：

```cpp
for (auto it = values.rbegin(); it != values.rend(); ++it) {
    std::cout << it->first << ' ' << it->second << '\n';
}
```

> [!important] `++it` 和 `--it` 是操作语义，不等于物理内存地址一定增减
> 在 `map` 的双向迭代器中，移动的是树的遍历顺序；在反向迭代器中，`++it` 沿**反向遍历序列**向前移动。

### 5.3 Exercise 3 — 迭代器、指针、引用：全部判断正确

```cpp
std::vector<int> v{10, 20, 30};
auto it = v.begin();
int* ptr = &v[0];
int& ref = v[0];
++it;
++ptr;
*it = 100;
*ptr = 200;
ref = 300;
// v = {300, 200, 30}
```

- `it` 和 `ptr` 都移动到第二个元素，对它依次赋 100、200。
- `ref` 仍绑定第一个元素，`ref = 300` 修改第一个元素。
- **引用不是一个可以通过 `++ref` 重定向的指针**；`++ref` 对整数而言只是数值加 1。

---

## 6. 练习中遇到的核心问题：Iterator Invalidation

**Iterator Invalidation（迭代器失效）**：容器操作之后，某些先前取得的迭代器、指针或引用不再允许用于原本的访问/操作。**绝不能依赖它“碰巧仍然指向一个内存位置”就继续使用。**

### 6.1 `vector::erase` 与 `map::erase` 的区别

| 操作 | 指向被删除元素的迭代器 | 指向删除位置之前的迭代器 | 指向其他未删除元素的迭代器 | 原 `end()` |
|---|---|---|---|---|
| `vector.erase(pos)` | 失效 | 仍有效 | **删除位置之后的全部失效** | 失效 |
| `map.erase(pos)` | 失效 | 仍有效 | **仍有效** | 仍有效 |
| `set.erase(pos)` | 失效 | 仍有效 | **仍有效** | 仍有效 |
| `list.erase(pos)` | 失效 | 仍有效 | **仍有效** | 仍有效 |

> [!note] 对 `vector` 的“之前/之后”是按删除前的元素顺序区分。这里讨论 `erase`，不是 `push_back` 或 `insert` 的所有失效规则。

**为什么？**

- `vector`：连续内存，删中间元素后，需要把后续元素往前移动；标准规定删除处及其后的迭代器失效。
- `map`：通常是树节点；删除某节点可能改变树结构，但不要求改变其他元素对象所在位置，因此其他节点的迭代器仍有效。
- `list`：双向链表；摘除一个节点后，其他节点仍独立存在。

```cpp
std::map<int,int> m{{1,10},{2,20},{3,30}};
auto it3 = m.find(3);
m.erase(2);
std::cout << it3->first; // 合法，3
```

```cpp
std::vector<int> v{10,20,30};
auto it3 = v.begin() + 2;
v.erase(v.begin() + 1);
// *it3; // UB：旧 it3 已失效
```

### 6.2 为什么删除循环要写 `it = erase(it)`？

因为**本次删除的正是 `it` 所指向的当前元素**，它在 `vector`、`map`、`list` 中都会失效。

```cpp
while (it != container.end()) {
    if (shouldRemove(*it)) {
        it = container.erase(it); // 得到下一个有效位置
    } else {
        ++it;                     // 没删才主动前进
    }
}
```

这里是解释性的伪通用代码；实际使用时须保证容器的 `erase` 接口及条件相匹配。

**`erase(it)` 的返回值：** 指向被删除元素后面那个元素的**有效迭代器**；若后面已经没有元素，返回新的 `end()`。

两种容器写法相同，**不意味着迭代器失效范围相同**。

### 6.3 `vector::push_back`、`reserve` 与失效

```cpp
std::vector<int> v{10, 20, 30};
v.reserve(10);
auto it = v.begin() + 1;
int* ptr = &v[1];
int& ref = v[1];
v.push_back(40); // 容量足够，不扩容
*it = 100;
*ptr = 200;
ref = 300;
// v == {10, 300, 30, 40}
```

- 若 `push_back` **发生重新分配**：原有所有元素的迭代器、指针、引用均失效。
- 若 **没有发生重新分配**：原有元素的迭代器、引用和指针保持有效，**原来的 `end()` 仍然失效**。
- `reserve(10)` 在获取迭代器/引用之前调用，保证后续元素总数不超过 10 时不用再重新分配；但是若在**获取迭代器之后**调用会导致重新分配的 `reserve`，也会使它们失效。

---

## 7. 进阶练习（Exercise 4–7）：原始错误与修正

### 7.1 Exercise 4 — `removeEven()`：正确的条件，错误的迭代器更新

最初代码：

```cpp
void removeEven(std::vector<int>& values) {
    auto it = values.begin();
    while (it != values.end()) {
        if (*it % 2 != 0) it++;
        else values.erase(it);  // BUG：旧 it 已失效
    }
}
```

错误是忽略 `erase` 返回值，继续使用失效的 `it`。修正：

```cpp
void removeEven(std::vector<int>& values) {
    auto it = values.begin();
    while (it != values.end()) {
        if (*it % 2 == 0) {
            it = values.erase(it);
        } else {
            ++it;
        }
    }
}
```

测试必须覆盖连续偶数、首尾都是偶数、空容器和全偶数等情况。

- 这版反复中间 `erase`，最坏时间 $O(n^2)$；额外空间 $O(1)$。
- **拓展**：`std::remove_if` + 一次 `erase` 可使整体时间达到 $O(n)$（以后学习 STL Algorithms 时再掌握）。

### 7.2 Exercise 5 — `removeBelow()`：`for` 无条件 `++it` 的陷阱

最初代码：

```cpp
for (auto it = scores.begin(); it != scores.end(); ++it) {
    if (it->second < threshold) scores.erase(it); // BUG
}
```

删除当前节点后旧 `it` 失效，`for` 尾部无条件 `++it` 就是对失效迭代器递增。

正确代码：

```cpp
void removeBelow(std::map<std::string, int>& scores, int threshold) {
    auto it = scores.begin();
    while (it != scores.end()) {
        if (it->second < threshold) {
            it = scores.erase(it);
        } else {
            ++it;
        }
    }
}
```

- 遍历检查每个元素一次；按已有迭代器删除，摊还单次 $O(1)$；整体摊还 $O(n)$，额外空间 $O(1)$（忽略 `std::string` 处理的细节）。
- **注意区分** `scores.erase(it)` 与 `scores.erase(key)`：前者已给出目标位置，后者需要按 Key 查找，复杂度不同。

### 7.3 Exercise 6 — 泛型 `countGreater()`：逻辑正确，空范围 `return;` 不合法

原始代码问题行：

```cpp
if (first == last) return; // 编译错误：函数返回 std::size_t
```

不必单独处理空范围，循环条件天然跳过空范围：

```cpp
template <typename Iterator>
std::size_t countGreater(Iterator first, Iterator last, int threshold) {
    std::size_t count = 0;
    for (auto it = first; it != last; ++it) {
        if (*it > threshold) ++count;
    }
    return count;
}
```

通用于 `vector`、`set` 等，不使用 `it + 1`，只要求可读取且可向前移动、比较的迭代器。

- 时间 $O(n)$，额外空间 $O(1)$。
- 与 `readPoints(std::istream& input)` 类似：算法与底层具体对象解耦。

### 7.4 Exercise 7 — 迭代器、指针、引用在扩容和删除后的状态

**A：** `reserve(10)` 后 `push_back(40)`，未扩容，三者有效；连续赋值给第二个元素：

```text
最终 v = {10, 300, 30, 40}
```

我的原回答 `{10,300,30}` 漏掉刚插入的第四个元素；“没有 UB”的判断正确。

**B：** 去掉 `reserve(10)`，不能保证 `push_back` 不扩容；可能导致旧迭代器、指针、引用全部失效。**“可能”不等于“一定”。**

**C：** 删除 `vector.begin()` 后，旧 `begin()+2` 迭代器失效。虽然原数据中的 `30` 仍然存在，**原来的迭代器不能继续使用**。

---

## 8. 我对复杂度的困惑：单次、总成本、摊还，分别是什么意思？

> [!important] 先从代码和数据结构出发，再写复杂度
> 不能仅凭“只有一个 `while` 循环”就断定 $O(n)$。必须考虑循环体里调用的 `erase()` 自身需要执行多少工作。

### 8.1 复杂度术语

- **Worst-case（最坏）**：最不利输入/状态下的成本上界。
- **Average-case（平均）**：依赖给定输入概率模型或数据分布的平均成本。
- **Amortized（摊还）**：研究**一长串操作的总代价**并分摊到操作上，不需要随机假设。
- **Auxiliary space（额外空间）**：算法额外申请的空间，不把已有输入容器本身算作新增空间。

### 8.2 为什么连续使用 `vector.erase(it)` 最坏 $O(n^2)$？

`vector` 的中间删除需要把之后的元素往前移动。如果全部元素都要删：

```text
初始： 2  4  6  8  10
删 2： 移动 4 个
删 4： 移动 3 个
删 6： 移动 2 个
删 8： 移动 1 个
删 10：移动 0 个
```

对 $n$ 个元素：

$$
(n-1)+(n-2)+\cdots+1+0=\frac{n(n-1)}2=O(n^2).
$$

注意：这是**这版反复调用 `erase` 的算法**的最坏成本，并非说“任何用 `vector` 删除所有偶数的方法都是 $O(n^2)$”。

### 8.3 为什么 `list` 同样的删除循环总共 $O(n)$？

`list` 为双向链表，已知迭代器时删除一个节点，只需调整邻接连接并销毁节点：单次 $O(1)$。遍历 $n$ 个节点，每个检查至多一次，因而总体 $O(n)$。

**更严格的因果关系：** “其他迭代器不失效”不是 $O(1)$ 的逻辑证明；二者共同来源于链表的节点组织方式。

### 8.4 为什么 `map.erase(iterator)` 是摊还 $O(1)$，总删除循环摊还 $O(n)$？

通常 `map` 是平衡树；按 **Key** 查找需要 $O(\log n)$，但拿着迭代器时已经知道待删节点，省去搜索。树结构调整的代价在操作序列分析中具有摊还常数界，标准库给出按迭代器删除**摊还 $O(1)$** 的保证。

如果迭代访问每个节点一次，删除每个不合条件的节点一次：总体摊还 $O(n)$。**不要把“单次删除摊还 O(1)”误读成“整个循环摊还 O(1)”**。

### 8.5 用动态数组扩容认识摊还成本

假设容量按 1、2、4、8、…… 增长。某次 `push_back()` 触发扩容，单次可能需要移动所有已有元素，最坏 $O(n)$；但插入 $n$ 个元素的总迁移次数受控于：

$$
1+2+4+8+\cdots<2n.
$$

连同新元素的插入，总成本是 $O(n)$，分摊到每次 `push_back()` 为**摊还 $O(1)$**。这**不是**“每次都只花常数工作”，也不是“随机情况下平均很快”。

> [!question]- 三道小自测（带提示）
> 1. 有 100 个元素的 `vector`，循环中一次次删除全部元素，为什么外层只有一个循环仍可能是 $O(n^2)$？  
>    **提示：** 第 1 次、最后 1 次删除分别需要移动多少个剩余元素？
> 2. `map.erase(key)` 为什么通常比 `map.erase(it)` 多一个查找成本？  
>    **提示：** 后者已经持有节点位置。
> 3. 若 `vector.push_back()` 某一次花费 $O(n)$，为什么仍能说长期连续追加的摊还成本是 $O(1)$？  
>    **提示：** 把所有重新分配的迁移次数相加，不只看单次。

---

## 9. 边界练习复盘：我已经独立判断正确的题

### 9.1 Map 删除

```cpp
std::map<int, int> m{{1,10},{2,20},{3,30}};
auto it1 = m.find(1);
auto it3 = m.find(3);
m.erase(it1);
```

我的答案：**仅 `it3` 仍有效**，不需要重新赋值；`it1` 已失效。✅

### 9.2 Vector 删除

```cpp
std::vector<int> v{10,20,30,40};
auto it1 = v.begin();
auto it3 = v.begin() + 2;
v.erase(v.begin() + 1);
```

我的答案：**仅 `it1` 仍有效**；`it3` 位于删除位置之后而失效。✅

### 9.3 List 删除与复杂度

我判断：使用 `list` 遍历删除所有偶数，**总时间 $O(n)$**。✅

进一步完善解释：按已有迭代器删除链表节点只需 $O(1)$，不是仅仅因为“其他迭代器没坏”；底层的双向链表结构同时解释了删除成本与迭代器稳定性。

---

## 10. 七道练习：可以独立编译运行的 C++17 参考代码

> [!example]- 完整代码（展开后复制到 `main.cpp`）
> ```cpp
> #include <algorithm>
> #include <cassert>
> #include <cstddef>
> #include <iostream>
> #include <map>
> #include <set>
> #include <sstream>
> #include <string>
> #include <vector>
>
> // 1. 显式迭代器查找
> bool containsValue(const std::vector<int>& values, int target) {
>     for (auto it = values.begin(); it != values.end(); ++it) {
>         if (*it == target) return true;
>     }
>     return false;
> }
>
> // 2. 反向遍历 map
> void printReverse(const std::map<std::string, int>& values,
>                   std::ostream& out = std::cout) {
>     auto it = values.end();
>     while (it != values.begin()) {
>         --it;
>         out << it->first << ' ' << it->second << '\n';
>     }
> }
>
> // 4. 遍历中删除 vector 偶数
> void removeEven(std::vector<int>& values) {
>     auto it = values.begin();
>     while (it != values.end()) {
>         if (*it % 2 == 0) {
>             it = values.erase(it);
>         } else {
>             ++it;
>         }
>     }
> }
>
> // 5. 删除 map 中低于阈值的项目
> void removeBelow(std::map<std::string, int>& scores, int threshold) {
>     auto it = scores.begin();
>     while (it != scores.end()) {
>         if (it->second < threshold) {
>             it = scores.erase(it);
>         } else {
>             ++it;
>         }
>     }
> }
>
> // 6. 适用于不同容器迭代器的算法
> template <typename Iterator>
> std::size_t countGreater(Iterator first, Iterator last, int threshold) {
>     std::size_t count = 0;
>     for (auto it = first; it != last; ++it) {
>         if (*it > threshold) ++count;
>     }
>     return count;
> }
>
> int main() {
>     assert(containsValue({1, 3, 5}, 3));
>     assert(!containsValue({1, 3, 5}, 4));
>     assert(!containsValue({}, 4));
>
>     std::map<std::string, int> ages{
>         {"Alice", 20}, {"Bob", 25}, {"Charlie", 30}};
>     std::ostringstream out;
>     printReverse(ages, out);
>     assert(out.str() == "Charlie 30\nBob 25\nAlice 20\n");
>     std::ostringstream emptyOut;
>     printReverse({}, emptyOut);
>     assert(emptyOut.str().empty());
>
>     std::vector<int> values{1, 2, 4, 5, 6, 7, 8};
>     removeEven(values);
>     assert((values == std::vector<int>{1, 5, 7}));
>     std::vector<int> allEven{2, 4, 6};
>     removeEven(allEven);
>     assert(allEven.empty());
>     std::vector<int> empty;
>     removeEven(empty);
>     assert(empty.empty());
>
>     std::map<std::string, int> scores{
>         {"Alice", 85}, {"Bob", 60}, {"Charlie", 92},
>         {"David", 55}, {"Eve", 70}};
>     removeBelow(scores, 70);
>     assert(scores.size() == 3);
>     assert(scores.count("Alice") == 1);
>     assert(scores.count("Charlie") == 1);
>     assert(scores.count("Eve") == 1);
>
>     std::vector<int> vv{1, 5, 8, 2, 9};
>     std::set<int> ss{1, 5, 8, 2, 9};
>     assert(countGreater(vv.begin(), vv.end(), 4) == 3);
>     assert(countGreater(ss.begin(), ss.end(), 4) == 3);
>     assert(countGreater(empty.begin(), empty.end(), 4) == 0);
>
>     // 7A：保证容量足够时，追加不会令现有元素引用失效
>     std::vector<int> preserved{10, 20, 30};
>     preserved.reserve(10);
>     auto it = preserved.begin() + 1;
>     int* ptr = &preserved[1];
>     int& ref = preserved[1];
>     preserved.push_back(40);
>     *it = 100;
>     *ptr = 200;
>     ref = 300;
>     assert((preserved == std::vector<int>{10, 300, 30, 40}));
>
>     // 不运行 7C 的失效迭代器解引用：UB 不是测试目标
>     std::cout << "All Lecture 6 tests passed!\n";
> }
> ```

编译命令：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic -O2 \
    main.cpp -o main
./main
```

若使用 GCC 的 libstdc++，可以额外开启迭代器调试（不能保证检测全部 UB）：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic -O0 -g \
    -D_GLIBCXX_DEBUG main.cpp -o main_debug
./main_debug
```

---

## 11. 最终复习表与学习边界

| 我现在应该记住 | 最短规则 |
|---|---|
| `end()` | 尾后位置，不能解引用 |
| 空范围 | `begin() == end()` |
| 反向遍历 | **先**判 `it != begin()`，**再** `--it` |
| 前置/后置递减 | `--it` 移动后使用；`it--` 产生旧值但也要移动 |
| `vector` 迭代器 | Random Access；支持 `it + n` |
| `map` / `set` 迭代器 | Bidirectional；支持 `--it`，不支持 `it + n` |
| `unordered_map` / `unordered_set` | Forward；顺序不保证 |
| `&x` | 取地址 |
| `*p` / `*it` | 解引用 |
| `ref = other` | 修改引用对象的值，不改变绑定 |
| `erase(it)` | 删除当前元素后接住返回的有效迭代器 |
| `vector::erase()` | 删除位置及其之后的迭代器失效 |
| `map::erase()` | 只有删除元素的迭代器失效 |
| `list::erase()` | 已有迭代器时单次删除 $O(1)$ |
| 摊还复杂度 | 分析操作**序列**总成本，不是每次都一样快 |
| 总时间复杂度 | 循环次数 ×（循环体实际操作成本）并适当求和 |

> [!summary] 本讲最终结论
> 1. **迭代器让容器与算法解耦**，但具体容器决定迭代器能支持哪些操作。
> 2. **指针是保存地址的类型化值**；迭代器借用了类似接口，但不等于所有迭代器都是指针。
> 3. **合法范围与有效性是两回事**：一个迭代器既要处在允许的位置，又不能因容器修改而失效。
> 4. 遍历中删除当前元素，优先记住 `it = erase(it)`；同时分析不同容器的内部结构和复杂度。
> 5. 大 O 和摊还分析暂时无需完全精通，后续结合数据结构逐步巩固即可；**不影响继续学习 C++**。

> [!question]- 睡醒后用 3 分钟自测
> 1. 空 `vector` 的 `begin()` 与 `end()` 关系是什么？
> 2. 为什么 `map` 可以从 `end()` 执行一次 `--it`，但不能在 `begin()` 再次 `--it`？
> 3. 为什么 `std::sort` 可以用于 `vector`，不能直接用于 `set`？
> 4. `int& ref = x; ref = y;` 修改了谁？
> 5. 从 `vector` 删除第二个元素后，原第三个元素的迭代器是否有效？
> 6. 为什么 `it = scores.erase(it)` 正确，`scores.erase(it); ++it` 错误？
> 7. 摊还 $O(1)$ 是否保证某一次操作一定是 $O(1)$？
> 8. 为什么用一个循环删除 `vector` 中全部偶数，最坏仍可能是 $O(n^2)$？

---

**下一讲：** Lecture 7 — Classes（类）。  
**复习关联：** [[CS106L_Lecture_05_Containers|Containers]] · [[CS106L_Lecture_04_Streams|Streams]] · [[CS106L_Lecture_03_Initialization_and_References|Initialization & References]]
