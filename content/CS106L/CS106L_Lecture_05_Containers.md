---
title: "CS106L Lecture 5 — Containers"
aliases:
  - "CS106L L5 容器"
  - "CS106L Lecture 5"
course: "Stanford CS106L Fall 2026"
lecture: 5
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-05-Containers.pdf"
tags:
  - cpp
  - CS106L
  - Cpp17
  - containers
  - stl
  - data-structures
  - programming-notes
status: reviewed
---

# CS106L Lecture 5 — Containers

> [!info] 课程信息
> **课程：** Stanford CS106L · Lecture 5  
> **主题：** Containers（容器）  
> **讲义：** [2026Fall-05-Containers.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-05-Containers.pdf)  
> **范围：** Slides 核心概念 + 七个已完成函数的复盘 + 可运行测试代码 + 下一讲 Iterators 的衔接。  
> **代码标准：** 除非特别说明，笔记中的代码使用 **C++17**。

> [!abstract] 一句话总结
> **容器不是单纯“保存一批数据”的工具。数据的排列方式、访问模式和插入删除需求，决定了应该用哪一种容器。** 选择容器前，先回答：我是否需要原始顺序？是否需要有序的 Key？是频繁查找，还是频繁在两端增删？

## 0. 本讲知识地图

| 模块 | 主要内容 | 核心问题 |
|---|---|---|
| Space-Time Tradeoff | 时间复杂度、额外空间、缓存 | 更快的查找需要怎样的数据组织？ |
| STL | Containers、Iterators、Algorithms、Functors | 如何让通用算法复用不同类型的数据结构？ |
| Sequence Containers | `vector`、`deque`、`array`、`list` | 顺序和位置是否重要？ |
| Associative Containers | `set`、`map`、`multiset`、`multimap` | 如何根据 Key 查找、去重或排序？ |
| Unordered Containers | `unordered_set`、`unordered_map`、哈希 | 不要求排序时，能否更快查找？ |
| Programming Practice | 7 个函数 + 错误复盘 | 如何从容器特性推导正确的算法？ |

关联前置知识：[[CS106L_Lecture_02_Types_and_Structs|Lecture 2：Types and Structs]] · [[CS106L_Lecture_03_Initialization_and_References|Lecture 3：Initialization & References]] · [[CS106L_Lecture_04_Streams|Lecture 4：Streams]]

---

## 1. 为什么需要不同的容器？Space-Time Tradeoff

### 1.1 车库整理的类比

一堆工具随意堆放时，寻找某把扳手可能需要逐一翻找；按类别整理以后，查找会更高效，但需要额外的组织与维护工作。

数据结构也一样：

- **没有额外索引的序列**：结构简单、内存利用和顺序遍历友好；寻找某个值可能需要线性扫描。
- **平衡搜索树**：维护有序关系；支持对数时间的按 Key 查找。
- **哈希表**：通过哈希定位元素；平均查找接近常数时间，但占用额外空间，也不维护原始顺序。

> [!important] 不能直接认为“复杂度小的容器一定更快”
> 大 O 描述的是规模增长趋势，不包含常数、缓存局部性、内存分配等因素。对于较小数据量，连续内存中的 `vector` 线性扫描，可能比指针跳转较多的 `map` 更快。

### 1.2 常见时间复杂度

| 复杂度 | 增长趋势 | 例子 |
|---|---|---|
| $O(1)$ | 与容器规模无关的上界 | `vector[i]`、`deque` 两端操作 |
| $O(\log n)$ | 对数级增长 | `map.find(key)` |
| $O(n)$ | 线性增长 | 遍历 `vector` 寻找一个值 |
| $O(n\log n)$ | 比线性更快增长 | 典型比较排序、反复插入 `set` |
| $O(n^2)$ | 平方级增长 | 无优化的双层全量比较 |

**例子：** 如果 $n=10^6$，那么 $\log_2 n\approx 20$，与 $n=10^6$ 相比增长非常慢。但“20”只是对数级的数量级示意，并非某次 `map` 查询的精确比较次数。

### 1.3 平均、最坏、摊还复杂度要分清

- **最坏（worst case）**：所有合法输入中，最不利情况的成本。
- **平均（average case）**：在特定输入或哈希假设下的平均成本。
- **摊还（amortized）**：把偶发的昂贵操作分摊到一系列操作上，不等于随机意义上的平均。

例如，`vector.push_back()` 有时会触发扩容，单次操作需要搬迁已有元素，可能达到 $O(n)$；但长期连续插入的**摊还成本**为 $O(1)$。

---

## 2. STL 与泛型编程

### 2.1 STL 四类典型组成

1. **Containers（容器）**：负责存储元素，例如 `vector`、`map`。
2. **Iterators（迭代器）**：表示元素位置，为通用算法提供访问方式。
3. **Algorithms（算法）**：查找、排序、变换等，例如 `std::sort`。
4. **Function objects / Functors（函数对象）**：提供自定义比较、变换等可调用行为。

```cpp
#include <algorithm>
#include <vector>

std::vector<int> numbers{4, 1, 3, 2};
std::sort(numbers.begin(), numbers.end()); // 结果 {1, 2, 3, 4}
```

`numbers` 是容器，`begin()/end()` 提供迭代器，`sort()` 是算法。迭代器会在 Lecture 6 重点学习。

### 2.2 Template（模板）与类型参数

```cpp
std::vector<int> ids;
std::vector<double> measurements;
std::vector<std::string> names;
```

同一个 `std::vector<T>` 类模板可以以不同类型为元素，而不需要手动编写三个几乎一样的容器类。

与 Lecture 2 的联系：

```cpp
using Point  = std::pair<double, double>;
using Points = std::vector<Point>;
```

这里 `std::pair`、`std::vector` 都是模板，`using` 则为某个**已经确定的具体类型**定义别名。`std::vector<int>` 和 `std::vector<double>` 本身是不同类型。

---

## 3. Sequence Containers：顺序容器

### 3.1 `std::vector`：动态增长的连续数组

```cpp
#include <vector>

std::vector<int> numbers{10, 20, 30};
numbers.push_back(40);
numbers[1] = 25;             // {10, 25, 30, 40}
```

**关键性质：**

- 元素的存储**连续**，可以按下标随机访问，$O(1)$。
- 在尾部 `push_back()` 的**摊还时间**为 $O(1)$。
- 在开头或中间插入/删除，通常要移动大量元素，$O(n)$。
- 扩容可能移动所有元素，使已有的指针、引用、迭代器失效。
- 顺序遍历通常具有良好的缓存局部性。

```cpp
std::vector<int> v{1, 2, 3};

std::size_t n = v.size();      // 元素个数，3
std::size_t cap = v.capacity(); // 已分配容量，至少为 3
```

> [!tip] `size()` 与 `capacity()` 不同
> `size()` 是**已经存在的元素数**；`capacity()` 是当前分配的存储可容纳的元素数。实现可能预留额外空间；不要假设特定的扩容倍率。

**`reserve()` 与 `resize()` 不要混淆：**

```cpp
std::vector<int> a;
a.reserve(100); // size == 0；预留容量，但不创建 100 个元素

a.resize(100);  // size == 100；现在确实有 100 个 int 元素
```

两种构造方法也不同：

```cpp
std::vector<int> a(3, 5); // {5, 5, 5}
std::vector<int> b{3, 5}; // {3, 5}
```

#### `operator[]` 与 `at()`

```cpp
std::vector<int> v{1, 2, 3};

int a = v[1];    // 2
int b = v.at(1); // 2

// v[10];     // 越界：未定义行为（UB）
// v.at(10);  // 越界：抛出 std::out_of_range
```

使用 `[]` 时必须自己保证下标合法。不要将“测试时恰好没崩溃”理解为正确。

### 3.2 `std::deque`：两端高效的队列

`deque` = **double-ended queue**，适合在两端频繁插入和删除。

```cpp
#include <deque>

std::deque<int> q{20, 30};
q.push_front(10);  // {10, 20, 30}
q.push_back(40);   // {10, 20, 30, 40}
q.pop_front();     // {20, 30, 40}
q.pop_back();      // {20, 30}
```

| 操作 | `vector` | `deque` |
|---|---|---|
| 下标访问 | $O(1)$ | $O(1)$ |
| 尾部插入 | 摊还 $O(1)$ | $O(1)$ |
| 头部插入/删除 | $O(n)$ | $O(1)$ |
| 元素是否整体连续 | 是 | 否，通常分段存储 |

> [!example] 只保留最近 K 个数据
> 新数据按原始顺序从队尾进入；如果超出容量，就从队首移除最早的数据。
>
> ```cpp
> std::deque<int> lastK;
> lastK.push_back(newValue);
> if (lastK.size() > k) {
>     lastK.pop_front();
> }
> ```
>
> 这里 `front` 和 `back` 对应的**时间语义**必须先想清楚：队首是旧数据，队尾是新数据。

### 3.3 `std::array`：长度固定的数组

```cpp
#include <array>
std::array<int, 3> a{10, 20, 30};
```

- 长度在编译时确定，是类型的一部分。
- 元素连续存储、随机访问 $O(1)$。
- 没有 `push_back()`，不能在运行时更改长度。

### 3.4 `std::list`：双向链表

```cpp
#include <list>
std::list<int> nums{2, 3};
nums.push_front(1);
nums.push_back(4);
```

- 不支持 `nums[2]` 这样的随机下标访问。
- 在**已经有有效迭代器指向目标位置**时，插入/删除节点可以是 $O(1)$。
- 但要先找到位置，往往仍要 $O(n)$ 遍历；每个节点也有额外指针开销。

> [!warning] 不要只看到 `list` 的插入是 $O(1)$ 就断定它更适合所有插入任务
> **已知位置**与**找到位置**是两种不同的成本；`vector` 的缓存局部性优势在现实中也非常重要。

---

## 4. Associative Containers：有序关联容器

### 4.1 `std::map<Key, Value>`：根据 Key 保存和查找 Value

```cpp
#include <map>
#include <string>

std::map<std::string, int> ages{
    {"Alice", 25},
    {"Bob",   30},
    {"Carol", 28}
};

ages["David"] = 31;
int aliceAge = ages.at("Alice");
```

有序 `map` 默认按 Key 的比较规则排序（通常是升序），而不是按插入先后顺序。

每个元素的类型近似从下面的声明理解：

```cpp
std::pair<const Key, Value>
```

**Key 为 `const`**，因为直接改变内部 Key 会破坏排序结构；Value 通常可修改。

Lecture 3 的结构化绑定在这里很方便：

```cpp
for (const auto& [name, age] : ages) {
    std::cout << name << ": " << age << '\n';
}
```

### 4.2 `operator[]` 的副作用：可能插入新元素

```cpp
std::map<std::string, int> counts;
counts["apple"]++;  // 若 apple 不存在，先插入 0，再 ++，得到 1
```

这一行为非常适合计数，但**只想查询**时可能造成意外插入：

```cpp
// counts["missing"]; // 会自动加入一个新键

if (counts.count("missing") != 0) { // C++17
    std::cout << counts.at("missing");
}
```

- `at(key)`：如果 Key 不存在，抛出 `std::out_of_range`。
- `count(key)`：对普通 `map` 返回 0 或 1。
- `find(key)`：返回迭代器，找不到则等于 `end()`。
- `contains(key)`：语义直观，但**需要 C++20**。

### 4.3 为什么查找是 $O(\log n)$？

`std::map` / `std::set` 通常实现为**自平衡搜索树**，常见结构是红黑树（Red-Black Tree）。

概念示意：

```text
          8
        /   \
       4     12
      / \   /  \
     2   6 10  14
```

查找 `10` 时可以根据大小关系沿少量节点往下搜索；平衡机制防止树退化得过深。

> [!note] 标准保证与常见实现
> C++ 标准要求 `map` 的典型按 Key 查找、插入、删除满足**对数复杂度**；并**没有**规定必须采用某一种具体树实现。

若以自定义类型作 Key，必须提供符合**严格弱序（strict weak ordering）**要求的比较规则。简单的 `struct Point { double x, y; };` 在 C++17 下不能直接作为默认 `map` Key 使用而不提供比较方式。

### 4.4 `std::set<Key>`：有序、去重

```cpp
#include <set>

std::set<int> s{3, 1, 2, 2, 3}; // 实际为 {1, 2, 3}
s.insert(4);
s.erase(1);
```

- `set` 中 Key 唯一。
- 默认按比较顺序排列。
- `insert()`、`find()`、`erase(key)` 等通常为 $O(\log n)$。

#### `insert()` 返回值：本讲最重要的 API 细节之一

```cpp
std::set<std::string> seen;

auto [it1, firstTime] = seen.insert("Alice"); // firstTime == true
auto [it2, again] = seen.insert("Alice");     // again == false
```

单元素插入（不带 hint）返回：

```cpp
std::pair<iterator, bool>
```

- `.first`：指向相应元素的迭代器。
- `.second`：**是否成功插入新元素**。

> [!warning] 不能把 `.second` 的布尔含义记反
> `seen.insert(x).second` 为 `true` 表示 **x 第一次出现**；`!seen.insert(x).second` 为 `true` 表示 **x 已存在**。两种任务使用的判断方向可能恰好相反。

### 4.5 允许重复 Key 的关联容器

| 容器 | 保存内容 | 允许重复 Key |
|---|---|---|
| `set` | Key | 否 |
| `multiset` | Key | 是 |
| `map` | Key → Value | 否 |
| `multimap` | Key → Value | 是 |

`multimap` 并不是把一个 Key 自动映射成 `vector<Value>`；它是允许出现多个具有相同 Key 的元素。

---

## 5. Unordered Associative Containers：哈希关联容器

### 5.1 `map` 与 `unordered_map` 的本质区别

| 性质 | `std::map` | `std::unordered_map` |
|---|---|---|
| 常见底层结构 | 平衡搜索树 | 哈希表 |
| 遍历是否按 Key 排序 | 是 | 否 |
| 查找时间 | 最坏 $O(\log n)$ | 平均 $O(1)$，最坏 $O(n)$ |
| 插入时间 | $O(\log n)$ | 平均 $O(1)$，最坏 $O(n)$ |
| 自定义 Key 需要 | 排序比较规则 | 哈希函数 + 相等判断 |
| 头文件 | `<map>` | `<unordered_map>` |

```cpp
#include <unordered_map>

std::unordered_map<int, int> frequency;
frequency[7]++;
frequency[4]++;
frequency[7]++;   // 现在 7 -> 2, 4 -> 1
```

**哈希函数**概念上把 Key 映射为整数哈希值：

$$
h: K \longrightarrow \{0,1,\ldots\}
$$

不同 Key 可能得到同一哈希值，称为 **collision（哈希冲突）**。哈希分布良好、负载因子合理时，平均查找通常接近 $O(1)$；大量冲突会使性能变差。

> [!danger] `unordered_map` 没有“插入顺序”语义
> 既不保证按 Key 升序，也不保证元素按照在原始 `vector` 中的出现顺序被遍历。这一点在 `firstUnique()` 练习中非常关键。

### 5.2 `std::unordered_set`：无需排序的去重与判重

```cpp
#include <unordered_set>

std::unordered_set<int> seen;
if (seen.insert(42).second) {
    // 42 是第一次出现
}
```

对于以“元素是否出现过”为主的需求，`unordered_set` 的插入与查找平均为 $O(1)$，而有序 `set` 为 $O(\log n)$。但它无法提供升序遍历结果，也没有同等的最坏复杂度保证。

### 5.3 选择之前，先问三个问题

1. **是否需要保留原始顺序？** `unordered_map` 和 `set` 都不能代替原始 `vector` 的先后顺序。
2. **是否需要按 Key 排序？** 若需要，考虑 `map` / `set`。
3. **是否只是希望快速查找或统计？** 若不要求排序，优先考虑 `unordered_map` / `unordered_set`。

---

## 6. 容器复杂度速查表

| 容器 | 按位置随机访问 | 根据值/Key 查找 | 典型高效插入/删除 | 顺序属性 |
|---|---|---|---|---|
| `vector` | $O(1)$ | 线性 $O(n)$ | 尾部插入摊还 $O(1)$ | 保存输入/序列顺序 |
| `deque` | $O(1)$ | 线性 $O(n)$ | 两端 $O(1)$ | 保存序列顺序 |
| `array` | $O(1)$ | 线性 $O(n)$ | 固定长度，不可增删 | 固定序列 |
| `list` | 不支持 | 线性 $O(n)$ | 已知迭代器位置 $O(1)$ | 保存序列顺序 |
| `set` / `map` | 不支持 | $O(\log n)$ | $O(\log n)$ | 按 Key 的比较顺序 |
| `unordered_set` / `unordered_map` | 不支持 | 平均 $O(1)$ | 平均 $O(1)$ | **无保证的遍历顺序** |

> [!tip] 默认选择
> 如果没有特殊理由，先考虑 `vector`；如果需要两端操作，考虑 `deque`；如果需要 Key→Value，考虑 `map` / `unordered_map`；如果只需要唯一性，考虑 `set` / `unordered_set`。

---

## 7. 我的七道编程练习与错误复盘

这一部分是我实际做过的题目，不只是讲义概念。每道题记录：**目标 → 曾经的错误 → 修正 → 为什么正确**。

### 7.1 `findMinimum()`：最小值与循环不变量

**要求：** 找到 `vector<double>` 的最小值；空容器抛出异常。

初期错误：

```cpp
// 错误：这实际上在更新最大值
if (x >= min) min = x;
```

即使变量名叫 `min`，只要比较符号是 `>=`，它维护的就是更大的值。

正确实现：

```cpp
#include <vector>
#include <stdexcept>

double findMinimum(const std::vector<double>& values) {
    if (values.empty()) {
        throw std::runtime_error("Empty vector has no minimum");
    }

    double minimum = values.front();
    for (double x : values) {
        if (x < minimum) minimum = x;
    }
    return minimum;
}
```

- **初始化不能随意写成 0**：如果全是正数，0 就会被错误保留。
- **循环不变量**：每完成一步，`minimum` 等于目前已遍历元素的最小值。
- 时间：$O(n)$；额外空间：$O(1)$。
- 进阶：后续可以用 `<algorithm>` 中的 `std::min_element`（Lecture 6 的迭代器会解释其参数）。

### 7.2 `findDoubleAgents()`：重复人员检测

**要求：** 给出“部门名 → 该部门人员 `set`”的 `map`，返回在两个及以上部门出现的人。

我最早的问题是设计了 `already` 集合，却忘记向它插入已经遇到的人员；因此任何人都不会被判断为重复。

学会了 `set::insert()` 的返回值后：

```cpp
std::set<std::string> findDoubleAgents(
    const std::map<std::string, std::set<std::string>>& departments
) {
    std::set<std::string> seen;
    std::set<std::string> doubleAgents;

    for (const auto& [department, agents] : departments) {
        for (const auto& agent : agents) {
            if (!seen.insert(agent).second) {
                doubleAgents.insert(agent);
            }
        }
    }
    return doubleAgents;
}
```

- `!seen.insert(agent).second`：当前人**此前已经出现过**。
- 内层本身是 `set`，同一部门不会重复列出同一人，因此第二次出现必定来自另一个部门。
- 假设有 $N$ 条部门人员记录、$M$ 个不同人员，时间上界 $O(N\log M)$（忽略字符串比较长度）；额外空间 $O(M)$。
- `department` 这次没有参与逻辑，但保留这个结构化绑定有助于读懂数据。

### 7.3 `uniqueValues()`：去重但保留首次出现顺序

**要求：** 对 `{5,3,5,1,3,2}` 返回 `{5,3,1,2}`。

我后来修改代码时曾经写成：

```cpp
if (!seen.insert(value).second) output.push_back(value); // 错误
```

这会保存**第二次及以后出现的值**，而不是首次出现的值。根本原因是把 `insert().second` 的含义记反了。

正确实现：

```cpp
std::vector<int> uniqueValues(const std::vector<int>& values) {
    std::set<int> seen;
    std::vector<int> output;
    output.reserve(values.size());

    for (int value : values) {
        if (seen.insert(value).second) {
            output.push_back(value);
        }
    }
    return output;
}
```

> [!important] 为什么不能直接返回 `set`？
> `set` 是按 Key 排序，而本题要求保留**原始的首次出现顺序**。所以需要一个 `vector` 保存输出序列，一个 `set` 负责判重。两个容器各司其职。

- 时间：`set` 版本 $O(n\log m)$，$m$ 为不同元素数量。
- 额外空间：$O(n)$；`reserve(n)` 预留输出 `vector` 的最大可能容量，减少扩容，但也可能预留多余空间。
- 可将 `set` 改为 `unordered_set`，预期平均时间变为 $O(n)$，且仍由输出 `vector` 保留顺序。

### 7.4 `keepLastK()`：deque 的方向与边界

**要求：** `keepLastK({10,20,30,40,50},3)` 返回 `{30,40,50}`。

我先后犯过三个容易混淆的错误：

1. `push_front(newValue)`：保存了最新在前的**反序序列**。
2. `if (size >= k)`：达到 `k` 就删除，结果只剩下最多 `k-1` 个。
3. 把前两点改好后，却写了 `pop_back()`：把刚加入的**最新值**删了，最后保留的是最早的 K 个。

最终逻辑应是：**新数据进入右边，最旧数据从左边离开；只有超过 K 才删除。**

```cpp
std::deque<int> keepLastK(
    const std::vector<int>& data,
    std::size_t k
) {
    std::deque<int> last;

    for (int value : data) {
        last.push_back(value);
        if (last.size() > k) {
            last.pop_front();
        }
    }
    return last;
}
```

边界检查：

| 输入 | 期望输出 |
|---|---|
| `{10,20,30,40,50}`, `k=3` | `{30,40,50}` |
| `{10,20,30}`, `k=0` | `{}` |
| `{10,20,30}`, `k=1` | `{30}` |
| `{10,20,30}`, `k=10` | `{10,20,30}` |
| `{}`, `k=5` | `{}` |

- 时间：$O(n)$。
- 额外空间：$O(\min(n,k))$。
- 若要实时维护最近 K 项的平均值，可考虑维护运行中的总和：加入时加新值，丢弃旧值时减去旧值；但 $k=0$ 时必须特殊处理，避免除以零。

### 7.5 `countWords()`：结合 Lecture 4 的流抽象

**要求：** 从任意 `std::istream&` 读取用空白分隔的单词，统计每个单词的出现次数。

我原来的双层解析版本是正确的：

```cpp
std::map<std::string, int> countWords(std::istream& input) {
    std::map<std::string, int> counts;
    std::string line;

    while (std::getline(input, line)) {
        std::istringstream lineStream{line};
        std::string word;
        while (lineStream >> word) {
            ++counts[word];
        }
    }
    return counts;
}
```

如果不需要行号或按行错误处理，还可以直接：

```cpp
std::map<std::string, int> countWords(std::istream& input) {
    std::map<std::string, int> counts;
    std::string word;
    while (input >> word) ++counts[word];
    return counts;
}
```

关键是 `counts[word]` 的行为：若没有该 Key，先插入一个初始化为 `0` 的 `int`，之后再自增。

> [!tip] Lecture 4 → Lecture 5 的迁移
> 函数依赖 `std::istream&`，而非具体文件类型：`std::ifstream`、`std::istringstream`、`std::cin` 都可以传入。这属于**接口抽象**，与容器本身的选择是两个独立问题。

- 设单词总数为 $n$、不同单词数为 $m$：基于 `map` 的统计进行约 $n$ 次树操作，复杂度 $O(n\log m)$（忽略字符串长度）。
- `map` 输出按 Key 排序。
- 如果词频统计不需要排序，可以考虑 `unordered_map`；如果之后还要打印字典序，则仍需额外排序。

### 7.6 `compareTeams()`：集合交、差与不必要的复制

定义：

$$
\begin{aligned}
\mathrm{common} &= A\cap B,\\
\mathrm{onlyA} &= A\setminus B,\\
\mathrm{onlyB} &= B\setminus A.
\end{aligned}
$$

我原来的代码先创建三个本地 `set`，随后使用：

```cpp
TeamComparison outp{common, onlyA, onlyB};
```

这样会把三个集合**复制**到 `outp`，没有必要。

还曾用 `common.contains(bb)` 判断 `onlyB`；逻辑正确，但直接判断 `a` 是否包含 `bb` 更贴近 $B\setminus A$ 的定义。

```cpp
struct TeamComparison {
    std::set<std::string> common;
    std::set<std::string> onlyA;
    std::set<std::string> onlyB;
};

TeamComparison compareTeams(
    const std::set<std::string>& a,
    const std::set<std::string>& b
) {
    TeamComparison result;

    for (const auto& name : a) {
        if (b.count(name)) result.common.insert(name);
        else result.onlyA.insert(name);
    }

    for (const auto& name : b) {
        if (!a.count(name)) result.onlyB.insert(name);
    }
    return result;
}
```

- 此处 `count()` 在普通 `set` 中返回 0 或 1，兼容 C++17。
- 两个输入集合若分别有 $a$、$b$ 个元素，粗略时间上界为 $O(a\log(b+1)+b\log(a+1)+(a+b)\log(a+b))$；通常概括成 $O((a+b)\log(a+b))$，忽略字符串长度与常数。
- 返回局部 `result` 时，编译器可以进行返回值优化；相较于先复制三个集合，设计上更简洁。

### 7.7 `firstUnique()`：哈希统计 ≠ 原始顺序

**要求：** `firstUnique({7,4,7,8,4,9})` 返回 `{true,8}`，因为 8 是最早出现且全局次数为 1 的元素。

我第一次的第二轮循环写成：

```cpp
for (const auto& [value, count] : counts) {
    if (count == 1) return {true, value};
}
```

这里如果 `counts` 是 `unordered_map`，它的遍历顺序**不保证**是 `values` 的出现顺序；可能先遇到 9，得到错误答案。

正确方法：**第一遍按哈希统计次数；第二遍重新按原始 `vector` 顺序寻找。**

```cpp
std::pair<bool, int> firstUnique(
    const std::vector<int>& values
) {
    std::unordered_map<int, int> counts;

    for (int value : values) {
        ++counts[value];
    }

    for (int value : values) {
        if (counts.at(value) == 1) {
            return {true, value};
        }
    }
    return {false, 0};
}
```

- 使用 `counts.at(value)` 是为了表达**查询已有 Key，不需要插入**。
- 平均时间：$O(n)$；最坏时间可能因严重哈希冲突退化。
- 额外空间：$O(m)$，其中 $m\leq n$ 是不同整数数量。

> [!success] 从七道题学到的共同原则
> **先写清楚不变量 / 顺序语义，再决定容器操作。**
> - `minimum` 必须始终代表“目前最小值”。
> - `set::insert().second` 的 `true` 意味着“第一次出现”。
> - `deque` 哪一端是最新、哪一端是最旧，决定使用哪个 `pop_*()`。
> - `unordered_map` 负责快速统计，但不能替代 `vector` 的原始顺序。

---

## 8. 七道练习：C++17 可运行参考实现

下面是整合版，包含所需头文件、七个函数与测试。**建议先独立完成，再折叠展开对照。**

> [!example]- 完整代码与 `assert` 测试（点击展开）
> ```cpp
> #include <cassert>
> #include <cstddef>
> #include <deque>
> #include <iostream>
> #include <map>
> #include <set>
> #include <sstream>
> #include <stdexcept>
> #include <string>
> #include <unordered_map>
> #include <vector>
> #include <utility>
>
> double findMinimum(const std::vector<double>& values) {
>     if (values.empty()) throw std::runtime_error("Empty vector");
>     double minimum = values.front();
>     for (double x : values) {
>         if (x < minimum) minimum = x;
>     }
>     return minimum;
> }
>
> std::set<std::string> findDoubleAgents(
>     const std::map<std::string, std::set<std::string>>& departments
> ) {
>     std::set<std::string> seen, doubles;
>     for (const auto& [department, agents] : departments) {
>         for (const auto& agent : agents) {
>             if (!seen.insert(agent).second) doubles.insert(agent);
>         }
>     }
>     return doubles;
> }
>
> std::vector<int> uniqueValues(const std::vector<int>& values) {
>     std::set<int> seen;
>     std::vector<int> output;
>     output.reserve(values.size());
>     for (int value : values) {
>         if (seen.insert(value).second) output.push_back(value);
>     }
>     return output;
> }
>
> std::deque<int> keepLastK(const std::vector<int>& data, std::size_t k) {
>     std::deque<int> output;
>     for (int value : data) {
>         output.push_back(value);
>         if (output.size() > k) output.pop_front();
>     }
>     return output;
> }
>
> std::map<std::string, int> countWords(std::istream& input) {
>     std::map<std::string, int> counts;
>     std::string word;
>     while (input >> word) ++counts[word];
>     return counts;
> }
>
> struct TeamComparison {
>     std::set<std::string> common, onlyA, onlyB;
> };
>
> TeamComparison compareTeams(
>     const std::set<std::string>& a,
>     const std::set<std::string>& b
> ) {
>     TeamComparison result;
>     for (const auto& name : a) {
>         if (b.count(name)) result.common.insert(name);
>         else result.onlyA.insert(name);
>     }
>     for (const auto& name : b) {
>         if (!a.count(name)) result.onlyB.insert(name);
>     }
>     return result;
> }
>
> std::pair<bool, int> firstUnique(const std::vector<int>& values) {
>     std::unordered_map<int, int> counts;
>     for (int value : values) ++counts[value];
>     for (int value : values) {
>         if (counts.at(value) == 1) return {true, value};
>     }
>     return {false, 0};
> }
>
> int main() {
>     assert(findMinimum({3.5, 1.2, 7.8}) == 1.2);
>     assert(findMinimum({-2.0, -7.8, 0.0}) == -7.8);
>
>     std::map<std::string, std::set<std::string>> departments{
>         {"Physics", {"Alice", "Bob"}},
>         {"Math", {"Bob", "Charlie"}},
>         {"CS", {"Alice", "David"}}
>     };
>     assert((findDoubleAgents(departments)
>             == std::set<std::string>{"Alice", "Bob"}));
>
>     assert((uniqueValues({5, 3, 5, 1, 3, 2})
>             == std::vector<int>{5, 3, 1, 2}));
>     assert(uniqueValues({}).empty());
>
>     assert((keepLastK({10, 20, 30, 40, 50}, 3)
>             == std::deque<int>{30, 40, 50}));
>     assert(keepLastK({10, 20}, 0).empty());
>     assert((keepLastK({10, 20}, 10)
>             == std::deque<int>{10, 20}));
>
>     std::istringstream text{"apple pear apple banana pear apple"};
>     auto freq = countWords(text);
>     assert(freq.at("apple") == 3);
>     assert(freq.at("pear") == 2);
>     assert(freq.at("banana") == 1);
>
>     const std::set<std::string> a{"Alice", "Bob", "Charlie"};
>     const std::set<std::string> b{"Bob", "Charlie", "David"};
>     auto comparison = compareTeams(a, b);
>     assert((comparison.common
>             == std::set<std::string>{"Bob", "Charlie"}));
>     assert((comparison.onlyA == std::set<std::string>{"Alice"}));
>     assert((comparison.onlyB == std::set<std::string>{"David"}));
>
>     assert((firstUnique({7, 4, 7, 8, 4, 9})
>             == std::make_pair(true, 8)));
>     assert((firstUnique({1, 1, 2, 2})
>             == std::make_pair(false, 0)));
>     assert((firstUnique({}) == std::make_pair(false, 0)));
>
>     std::cout << "All container tests passed!\n";
> }
> ```

编译命令：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic -O2 main.cpp -o main
./main
```

> [!warning] `assert()` 的用途与局限
> `assert(expr)` 适合在学习中快速发现错误；定义 `NDEBUG` 的构建可能移除断言。它不是正式项目中唯一的错误处理手段。真正的测试应覆盖正常输入、空容器、边界长度、重复元素和顺序要求。

### 8.1 每个函数至少应测的情况

| 函数 | 普通输入 | 边界/陷阱 |
|---|---|---|
| `findMinimum` | 正负混合值 | 全正数、空容器、仅一个元素 |
| `findDoubleAgents` | 两部门重复人名 | 没有重复、空部门、同名跨三部门 |
| `uniqueValues` | 重复且乱序 | 完全不重复、全部相同、空容器 |
| `keepLastK` | `n > k > 0` | `k=0`、`k=1`、`k>n` |
| `countWords` | 多个重复单词 | 空输入、换行、大小写区别 |
| `compareTeams` | 部分交集 | 两个空集合、完全相同、完全不相交 |
| `firstUnique` | 多个唯一值 | 全部重复、空容器、仅一个值 |

---

## 9. 错误模式复盘：从“会写”到“可验证”

### 9.1 三类最常犯的错误

**A. 循环不变量没有写清楚**

```cpp
if (x >= minimum) minimum = x; // 找最大值，不是最小值
```

**B. 布尔返回值含义写反**

```cpp
if (!seen.insert(x).second) { /* x 已存在 */ }
if ( seen.insert(x).second) { /* x 是新元素 */ }
```

**C. 容器顺序语义与题意不一致**

```cpp
q.push_back(newValue);
q.pop_back(); // 删除的恰好是最新值，不符合“保留最近 K 个”
```

以及：

```cpp
for (const auto& [key, value] : unorderedMap) {
    // 这里的迭代顺序不是原始 vector 的顺序
}
```

> [!tip] 写算法前做三个动作
> 1. 用一句话定义循环维护的状态，例如“seen 包含此前遇到的全部元素”。
> 2. 随手画出 3–5 个元素的演变（尤其是队首、队尾）。
> 3. 刻意写一个能推翻错误实现的测试：`k=0`、全正数、重复元素、多个唯一值。

### 9.2 语言标准与头文件

```cpp
#include <stdexcept>       // std::runtime_error
#include <unordered_map>   // std::unordered_map
#include <unordered_set>   // std::unordered_set
#include <map>
#include <set>
#include <deque>
#include <vector>
#include <sstream>
```

- `std::set::contains` / `std::map::contains` / `std::unordered_map::contains` 是 **C++20** 接口。
- 在 **C++17** 下可以使用 `count(key)`、`find(key)`。
- 不应该指望 `<exception>` 恰好间接包含 `std::runtime_error`；对应头文件是 `<stdexcept>`。
- `int`、`double` 这样的小标量用 `for (int x : values)` 通常比 `const auto&` 更直接；大对象（例如 `std::string`、嵌套容器）遍历时优先考虑 `const auto&`。

---

## 10. 为 Lecture 6：Iterators 做准备

本讲反复出现：

```cpp
std::vector<int> numbers{5, 2, 9};
auto first = numbers.begin();
auto last  = numbers.end();
```

- `begin()` 表示第一个元素的位置。
- `end()` 表示**最后一个元素之后**的位置，而不是最后一个元素本身。
- 迭代器可以充当 STL 算法的通用访问接口；不同容器提供的迭代器能力并不完全相同。

```cpp
#include <algorithm>

auto it = std::min_element(numbers.begin(), numbers.end());
if (it != numbers.end()) {
    std::cout << *it << '\n';
}
```

之后需要掌握：**迭代器的解引用、递增、有效范围、不同迭代器类别，以及操作容器导致的失效规则**。

> [!question]- 自测：能否不用翻笔记回答？
> 1. 为什么 `vector.push_back()` 的单次最坏复杂度与摊还复杂度不同？
> 2. 为什么 `reserve(100)` 后 `vector.size()` 仍然可能是 0？
> 3. 为什么 `std::map<std::string, int>` 使用 `operator[]` 读取一个不存在的 Key 会修改容器？
> 4. `set::insert(x).second` 什么时候为 `true`？
> 5. 为什么 `firstUnique()` 不能遍历 `unordered_map` 找“第一个”元素？
> 6. 为什么 `keepLastK()` 应采用 `push_back` + `pop_front`？
> 7. 如果 `std::set` 已经排序，为什么 `uniqueValues()` 仍需 `vector`？
> 8. 为什么不能直接把 `map` 的 $O(\log n)$ 和 `unordered_map` 的平均 $O(1)$ 当作实际运行时间的绝对排名？

> [!summary] 本讲最终结论
> 1. `vector`：默认顺序容器，连续内存、随机访问快。
> 2. `deque`：两端高效，尤其适合维护有限长度窗口。
> 3. `set` / `map`：根据 Key 组织、有序、对数级查找。
> 4. `unordered_set` / `unordered_map`：哈希组织、平均常数时间查找，但遍历无顺序保证。
> 5. **只选择容器还不够：要验证循环不变量、判断返回值含义、尊重顺序语义，并在 `main()` 中主动运行边界测试。**

---

**下一讲：** Lecture 6 — Iterators。  
**复习索引：** [[CS106L_Lecture_04_Streams|Streams]] · [[CS106L_Lecture_03_Initialization_and_References|Initialization & References]] · [[CS106L_Lecture_02_Types_and_Structs|Types & Structs]]
