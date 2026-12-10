---
title: "CS106L Lecture 10 — Lambdas and Functors"
aliases:
  - "CS106L L10 Lambdas & Functors"
  - "CS106L 第十讲 Lambda 与函数对象"
  - "CS106L Lecture 10"
course: "Stanford CS106L Fall 2026"
lecture: 10
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-10-LambdasAndFunctors.pdf"
tags:
  - cpp
  - CS106L
  - lambdas
  - captures
  - functors
  - callable
  - predicates
  - STL-algorithms
  - ranges
  - views
  - lazy-evaluation
  - cpp-practice
status: completed-and-reviewed
---

# CS106L Lecture 10 — Lambdas & Functors

> [!info] 课程与学习记录
> - **来源：** [Stanford CS106L Fall 2026 — Lambdas and Functors](https://web.stanford.edu/class/cs106l/lectures/2026Fall-10-LambdasAndFunctors.pdf)。
> - **本次学习顺序：** Predicate → 函数作为参数 → Lambda/Capture → Functor → STL Algorithms → Ranges/Views。
> - **完成练习：** `findIf` + 3 种捕获、`ThresholdPredicate`、Functor/Lambda 自定义排序、`filter | transform`。
> - **标准版本：** Lambda 基础始于 C++11；本笔记主要示例用 **C++17**；`std::ranges` / `std::views` 需要 **C++20**；`std::ranges::to` 是 **C++23**。
> - **阅读提示：** “讲义知识”、“实际编程记录”、“延伸与易错点”分别标注。本文件可直接放进 Obsidian。

> [!abstract] 一句话总结
> **函数模板抽象类型；Lambda / Functor 抽象可执行的行为；STL Algorithms 接受这些行为；Ranges / Views 再把一系列行为组合为可惰性遍历的数据处理流程。**

**前置课程：** [[CS106L_Lecture_03_Initialization_and_References|L3 References]] · [[CS106L_Lecture_06_Iterators_and_Pointers|L6 Iterators]] · [[CS106L_Lecture_07_Classes_Inheritance_and_Virtuality|L7 Classes]] · [[CS106L_Lecture_08_Class_Templates_and_Const_Correctness|L8 Class Templates]] · [[CS106L_Lecture_09_Function_Templates|L9 Function Templates]]

---

## 0. 学习路线与知识地图

| 讲义主题（顺序） | 重点 | 我需要回答的问题 |
|---|---|---|
| Predicate 与函数参数 | 一元/二元谓词，`find_if` | 如何把“判断是否符合条件”交给调用者？ |
| Lambda | 匿名可调用对象与捕获 | 如何让一个一参数谓词使用外部的运行时阈值？ |
| Functor | 类的 `operator()` | 为什么一个对象能够像函数一样使用？ |
| Lambda 的闭包类型 | 捕获状态与 `operator()` | Lambda 和类模板、Functor 有何联系？ |
| STL Algorithms | `find_if` / `sort` / `count_if` / `transform` | 算法如何复用自定义逻辑？ |
| Ranges & Views | `filter` / `transform` / 惰性计算 | 为什么不必先造一个中间 `vector`？ |

```text
Containers + Iterators
        ↓
Function Templates（不同数据类型）
        ↓
Callables（函数指针 / Functor / Lambda）
        ↓
STL Algorithms（算法接受自定义操作）
        ↓
Ranges + Views（组合、按需遍历）
```

---

# Part I — Predicates 与函数作为参数

## 1. 从 L9 的 findValue 出发

上一讲已经能够独立实现：

```cpp
// C++17

template <typename Iterator, typename T>
Iterator findValue(Iterator first, Iterator last, const T& value) {
    for (auto it = first; it != last; ++it) {
        if (*it == value)
            return it;
    }
    return last;
}
```

这个泛型算法已经不依赖容器类型，却仍将“如何判断”写死为 `*it == value`。

现在想查找：
- 第一个偶数；
- 第一个大于用户输入阈值的元素；
- 第一个满足复杂条件的对象。

**问题的本质：** 算法的 **遍历规则** 不变，但 **接受条件** 不同。

我们把判断过程也变成一个参数：

```cpp
template <typename Iterator, typename Predicate>
Iterator findIf(Iterator first, Iterator last, Predicate pred) {
    for (auto it = first; it != last; ++it) {
        if (pred(*it))
            return it;
    }
    return last;
}
```

- `Iterator`：用于操作迭代器；
- `Predicate`：用于推导谓词的可调用对象类型；
- `pred(*it)`：对当前元素执行谓词，得到可用于 `if` 条件的结果；
- 返回类型仍然是 `Iterator`，因为我们要返回元素位置，而不是元素值。

> [!tip] 算法与策略分离
> `findIf` 不关心“什么叫符合条件”，它只负责遍历与提前结束。调用者通过 `pred` 提供判断逻辑。这是典型的泛型算法设计。

## 2. Predicate（谓词）

谓词是**用于判断条件的可调用对象**；在此例中，其调用结果必须可转换为 `bool`。

### 一元谓词（Unary Predicate）

```cpp
bool isEven(int x) {
    return x % 2 == 0;
}

bool isPositive(int x) {
    return x > 0;
}
```

调用方式：`pred(x)`。适合 `find_if`、`count_if`、`copy_if` 等。

### 二元谓词（Binary Predicate）

```cpp
bool lessThan(int a, int b) {
    return a < b;
}
```

调用方式：`pred(a, b)`。排序比较器是二元谓词的一种，但需要满足额外的**严格弱序**要求。

> [!warning] Predicate 不等于“普通函数”
> 满足相应调用语法的 Lambda、Functor、函数指针等都可以是谓词。重点在可调用接口，而不是它的具体类型。

### 把普通函数传给模板

```cpp
#include <vector>

std::vector<int> v{1, 3, 8, 10};
auto it = findIf(v.begin(), v.end(), isEven);
```

`isEven` 没有 `()`，因为这里是**传入可调用对象**，不是立即调用函数。传入该模板形参时，普通函数名可衰变为函数指针。例如：

```cpp
bool (*p)(int) = &isEven;
```

`p(8)` 也是合法调用。

## 3. 为什么只使用普通函数不方便？

假设需要判断 `x < threshold`，而阈值在运行时获得：

```cpp
int threshold;
std::cin >> threshold;
```

普通二参数函数当然可以写：

```cpp
bool lessThan(int x, int threshold) {
    return x < threshold;
}
```

但 `findIf` 只执行 `pred(*it)`，只向谓词传递一个待判断的元素。二参数函数不能直接匹配这个调用接口。

**需求：** 保留 `threshold` 这个状态，却让调用仍是 `pred(x)`。这正好引出 Lambda 和 Functor。

---

# Part II — Lambda Expressions（匿名可调用对象）

## 4. Lambda 基础语法

```cpp
int threshold = 20;

auto greaterThanThreshold = [threshold](int x) {
    return x > threshold;
};

bool answer = greaterThanThreshold(25); // true
```

形式：

```cpp
[capture-list](parameter-list) -> return-type {
    body
}
```

其中 `-> return-type` 经常可以省略，编译器会根据返回语句推导。

| 部分 | 例子 | 含义 |
|---|---|---|
| Capture list | `[threshold]` | 捕获外部的局部状态 |
| Parameters | `(int x)` | 调用时显式传入的参数 |
| Body | `{ return x > threshold; }` | 可调用对象执行的代码 |
| Trailing return type（可选） | `-> bool` | 显式指定返回类型 |

**最重要：** `threshold` 不是 `greaterThanThreshold` 的函数参数。创建这个 Lambda 对象时，它已被捕获。

例如直接传递 Lambda：

```cpp
auto it = findIf(
    v.begin(), v.end(),
    [threshold](int x) { return x > threshold; }
);
```

### 没有捕获的 Lambda

```cpp
auto square = [](int x) {
    return x * x;
};

// square(5) == 25
```

这里 `[]` 表示不捕获局部状态。

### Generic Lambda（扩展：C++14）

```cpp
auto square = [](auto x) {
    return x * x;
};

// square(3)   -> int
// square(2.5) -> double
```

这与函数模板的想法很接近：Lambda 的 `operator()` 可以是一个函数模板。

---

## 5. Capture 规则：重点！

| 捕获写法 | 含义 | 典型用途 |
|---|---|---|
| `[]` | 不捕获 | 纯判断操作 |
| `[x]` | 按值捕获 `x` | 保存创建时的阈值 |
| `[&x]` | 按引用捕获 `x` | 修改外部计数器 |
| `[x, &y]` | `x` 值捕获、`y` 引用捕获 | 读取阈值 + 累计数据 |
| `[=]` | 用到的合适局部变量默认按值捕获 | 简化较长的捕获列表 |
| `[&]` | 用到的合适局部变量默认按引用捕获 | 局部快速编写，但要注意生命周期 |
| `[&, x]` | 默认引用，单独把 `x` 按值捕获 | 混合策略 |
| `[=, &y]` | 默认值捕获，单独把 `y` 按引用捕获 | 混合策略 |

> [!note] 对默认捕获的准确理解
> `[=]`、`[&]` 并非机械复制/引用作用域中**全部变量**；实际发生的隐式捕获受变量是否被使用以及语言规则约束。成员变量、`this` 的捕获另有专门规则，不能简单等同于普通局部变量。

### 5.1 按值捕获 `[x]`：在创建时保存副本

```cpp
int x = 10;

auto f = [x]() {
    return x;
};

x = 20;

// f() == 10
// x   == 20
```

Lambda 在创建时保存了当时的 `x = 10`。之后修改原变量，不会改变捕获副本。

### 5.2 按引用捕获 `[&x]`：访问原变量

```cpp
int x = 10;

auto f = [&x]() {
    return x;
};

x = 20;

// f() == 20
```

可以通过引用捕获更新原变量：

```cpp
int counter = 0;

auto increment = [&counter]() {
    ++counter;
};

increment();
increment();
// counter == 2
```

**对比：**

- `[x]`：保存一份状态，通常更容易管理闭包的生命周期；
- `[&x]`：不复制 `x`，读写的是原对象，但必须保证被引用对象在调用时仍然有效。

### 5.3 mixed capture（本讲练习重点）

```cpp
int threshold = 20;
int sum = 0;

auto pred = [threshold, &sum](int x) {
    sum += x;
    return x > threshold;
};
```

这正是我在本节 Exercise 1 最后写出的版本。

- `threshold`：只读，值捕获；
- `sum`：需要让外部观察到更新，引用捕获；
- 返回 `x > threshold`：满足 `Predicate` 接口。

### 5.4 `mutable` 与按值捕获

通常 Lambda 的闭包调用运算符是 `const` 限定的，所以：

```cpp
int x = 10;

auto f = [x]() {
    // ++x; // 错：默认不能修改按值捕获的副本
    return x;
};
```

需要内部修改副本时，可以写 `mutable`：

```cpp
int x = 10;

auto f = [x]() mutable {
    return ++x;
};

// f() == 11
// f() == 12
// 外部 x 仍是 10
```

> [!important] `mutable` 不会把值捕获变成引用捕获
> 修改的是闭包对象内部的那份状态。外部原变量不变。

### 5.5 悬空引用：引用捕获的生命周期危险

```cpp
auto makeBadLambda() {
    int x = 42;

    return [&x]() {
        return x;
    };
}

auto f = makeBadLambda();
// f(); // 未定义行为：x 的生命周期已结束
```

该代码的问题不是不能创建 Lambda，而是后续调用将访问一个已结束生命周期的局部变量。

更安全的改法：

```cpp
auto makeSafeLambda() {
    int x = 42;
    return [x]() { return x; };
}
```

**结论：** 可调用对象是否能够被“保存并延后执行”，会直接影响捕获选择。异步任务、回调、返回 Lambda 的函数尤其要小心引用捕获。

---

## 6. 重要语义：谓词应返回判断结果，而不是元素值

这是本次练习亲自犯过的错误，应特别记录。

错误：

```cpp
[](int x) {
    if (x % 2 == 0)
        return x;
}
```

问题：

1. `findIf` 想知道是否满足条件，逻辑上应返回 `bool`；
2. `return x;` 的值为 `int`，隐式转 `bool` 时 **0 为 false，非零为 true**，所以偶数 `0` 会被误判；
3. 奇数路径无 `return`，而 Lambda 被推导为非 `void` 返回类型；**执行到末尾属于未定义行为**。

正确：

```cpp
[](int x) {
    return x % 2 == 0;
}
```

另一种错误：

```cpp
[threshold](int x) {
    if (x > threshold)
        return x;
}
```

正确：

```cpp
[threshold](int x) {
    return x > threshold;
}
```

> [!warning] 不是所有谓词都必须声明返回类型 `bool`
> `if (pred(x))` 允许一个合适的、可上下文转换为 `bool` 的结果；**但自己设计布尔判断的 Lambda 时，直接返回布尔表达式最清晰、最稳健。**

---

# Part III — Functors 与 Lambda 的底层模型

## 7. Functor（Function Object）

Functor 是定义了函数调用运算符 `operator()` 的类型的对象。

```cpp
class Multiplier {
private:
    int factor_;

public:
    explicit Multiplier(int factor)
        : factor_(factor) {}

    int operator()(int x) const {
        return x * factor_;
    }
};

Multiplier timesFive{5};
// timesFive(10) == 50
```

这里：

```cpp
timesFive(10);
```

实际上会调用：

```cpp
timesFive.operator()(10);
```

**Functor 的核心优势：它既是对象（可以保存状态），又能作为函数一样调用。**

与普通函数的对比：

```cpp
int multiply(int x, int factor) {
    return x * factor;
}
```

普通函数每次要显式传两个参数；`Multiplier{5}` 已经保存了因子 5，调用时只需传 `x`。

### 为什么 `operator()` 通常写 `const`？

```cpp
bool operator()(int x) const;
```

因为一个只负责读取状态并执行判断的 Functor 通常不应修改自身成员。`const` 使它可用于更多需要 `const` 调用的场景，也使接口表达更准确。

但**不是所有可调用对象的 `operator()` 都必须是 `const`**；例如有状态计数器可以实现非 `const` 调用。

### 标准库 Functor

```cpp
#include <functional>

std::greater<int> greater;
// greater(10, 5) == true
```

`std::greater<int>{}` 是一个二元比较器，适合 `std::sort` 的第三参数；但它**不能直接作为一元谓词**传给我们原本的 `findIf`。

---

## 8. Lambda 的闭包类型（Closure Type）

```cpp
int threshold = 20;

auto pred = [threshold](int x) {
    return x > threshold;
};
```

可以**近似**理解成编译器帮我们生成下面这个类型与对象：

```cpp
class GreaterThanThreshold {
private:
    int threshold_;

public:
    explicit GreaterThanThreshold(int threshold)
        : threshold_(threshold) {}

    bool operator()(int x) const {
        return x > threshold_;
    }
};

GreaterThanThreshold pred{threshold};
```

对应关系：

| Lambda | Functor 近似对应 |
|---|---|
| `[threshold]` | 内部保存捕获的状态 |
| `(int x)` | `operator()(int x)` |
| 函数体 | `operator()` 的函数体 |
| `auto pred = ...` | 创建闭包对象 |
| `pred(25)` | 调用 `pred.operator()(25)` |

> [!important] 这是模型，不是编译器必须生成的源码
> 标准定义了闭包类型的行为，但不要求编译器生成上面这个名为 `GreaterThanThreshold` 的类，也不保证其成员名、布局或具体机器码与示例相同。

### 为什么 Lambda 常与 `auto` 搭配？

每一个 Lambda 表达式产生一种**独特的闭包类型**，它通常没有可以直接书写的名字：

```cpp
auto f = [](int x) { return x + 1; };
auto g = [](int x) { return x + 1; };
```

即使源代码看起来相同，`f` 和 `g` 的闭包类型也不同。

### 为什么函数模板特别适合接受 Lambda？

```cpp
template <typename Iterator, typename Predicate>
Iterator findIf(Iterator first, Iterator last, Predicate pred);
```

`Predicate` 由编译器推导。只要传入对象支持 `pred(*it)` 这一调用形式，便可以把它用于相应的算法。

**关键是接口要求，而非必须继承某个固定的“函数基类”。**

---

# Part IV — STL Algorithms

## 9. 通用算法与自定义行为

```cpp
#include <algorithm>
```

| 函数 | 作用 | 典型自定义行为 |
|---|---|---|
| `std::find` | 找指定值 | 值相等判断 |
| `std::find_if` | 找第一个满足条件的元素 | 一元谓词 |
| `std::count_if` | 统计满足条件的元素个数 | 一元谓词 |
| `std::copy_if` | 复制满足条件的元素 | 一元谓词 |
| `std::transform` | 对区间应用函数 | 一元或二元变换 |
| `std::sort` | 排序 | 二元比较器 |
| `std::max_element` | 找最大元素 | 二元比较器 |

### 9.1 `std::find_if`

```cpp
std::vector<int> v{1, 3, 5, 8, 10};

auto it = std::find_if(v.begin(), v.end(), [](int x) {
    return x % 2 == 0;
});

// it != v.end()，*it == 8
```

这与自己实现的 `findIf` 思路相同。实际项目通常优先使用成熟的标准库算法。

### 9.2 `std::count_if`

```cpp
std::vector<int> v{1, 2, 3, 4, 5, 6};

auto n = std::count_if(v.begin(), v.end(), [](int x) {
    return x % 2 == 0;
});

// n == 3
```

### 9.3 `std::transform`

```cpp
std::vector<int> in{1, 2, 3, 4};
std::vector<int> out(in.size());

std::transform(in.begin(), in.end(), out.begin(), [](int x) {
    return x * x;
});

// out = {1, 4, 9, 16}
```

如果输出容器一开始为空，可以使用插入迭代器：

```cpp
#include <iterator>

std::vector<int> out;
std::transform(in.begin(), in.end(),
               std::back_inserter(out),
               [](int x) { return x * x; });
```

> [!warning] 输出迭代器必须有效
> `std::transform(..., out.begin(), ...)` **不会自动扩大 `out` 容量或大小**。没有预先准备足够的元素时，应使用 `std::back_inserter(out)` 或先 `resize`。

### 9.4 `std::sort` 与自定义比较器

```cpp
std::vector<int> v{4, 1, 8, 3};

std::sort(v.begin(), v.end(), [](int a, int b) {
    return a > b;
});

// v = {8, 4, 3, 1}
```

比较器回答的是“**a 是否应排在 b 前面**”，不是“谁比较大”或“返回较小的数”。

---

## 10. 排序比较器的严格弱序（Strict Weak Ordering）

对于常见数值比较器，应保证：

```cpp
comp(a, a) == false;
```

例如：

```cpp
return a < b;   // 常见有效形式
return a <= b;  // 错误：a 与自身比较可能为 true
```

`std::sort` 要求比较器实现严格弱序。如果不满足，可能导致未定义行为。

### 绝对值排序与“比较等价”

```cpp
[](int a, int b) {
    return std::abs(a) < std::abs(b);
}
```

对 `-3` 与 `3`：

```cpp
comp(-3, 3) == false;
comp(3, -3) == false;
```

因此 `-3` 和 `3` 在此比较器下**等价，但数值并不相等**。

`std::sort` 不保证等价元素之间保留原始相对顺序；如需稳定性，可以用 `std::stable_sort`。

或者添加 Tie-breaker（第二排序关键字）：

```cpp
[](int a, int b) {
    if (std::abs(a) != std::abs(b))
        return std::abs(a) < std::abs(b);
    return a < b;
}
```

**边界提醒：** `std::abs(INT_MIN)` 对常见 32 位 `int` 无法表示正结果；构建通用的整数绝对值比较器时要单独处理这一情况。练习数据不涉及该边界。

---

# Part V — Ranges & Views（C++20）

## 11. 为什么引入 Ranges？

传统迭代器算法：

```cpp
auto it = std::find(v.begin(), v.end(), 5);
```

C++20：

```cpp
#include <algorithm>
#include <ranges>

auto it = std::ranges::find(v, 5);
```

Range 可以直观理解为一种支持按照起点/终点遍历其元素的对象；严谨地说由 C++20 的 `std::ranges::range` Concept 等规则定义。

> [!note] Ranges 没有取代 Iterators
> Ranges 版本的算法通常也有接收迭代器与哨兵（sentinel）的重载。我们在 L6 实现的 `begin()`/`end()` 仍然有用。

## 12. View 是什么？

View 可以被理解为**一种轻量的、通常惰性地适配其他 Range 的 Range**。

常用适配器：

```cpp
std::views::filter(predicate)
std::views::transform(function)
std::views::take(n)
std::views::drop(n)
```

可以使用 `|` 将它们串联：

```cpp
std::vector<int> v{1, 2, 3, 4, 5, 6};

auto result = v
    | std::views::filter([](int x) {
        return x % 2 == 0;
    })
    | std::views::transform([](int x) {
        return x * x;
    });
```

对应处理链：

```text
输入         1  2  3  4  5  6
               ↓ filter 偶数
通过筛选        2     4     6
               ↓ transform 平方
消费时输出      4    16    36
```

## 13. Lazy Evaluation（惰性求值）到底是什么意思？

这也是本次练习最后主动提出的问题：

> 我知道创建 View 时没有立刻执行完整处理；那它究竟是逐个元素做 filter/transform，还是先筛选完再整体平方？

**重要结论：通常是按迭代需求逐个推进（interleaved / element-wise），而不是先生成完整筛选结果，再完整变换。**

假设 `v = {1,2,3,4}`，消费这个复合 View 的过程可以近似理解为：

```text
查找可输出元素：
  filter(1) → false
  filter(2) → true
  transform(2) → 4
  输出 4
继续：
  filter(3) → false
  filter(4) → true
  transform(4) → 16
  输出 16
```

因此，可以避免显式创建中间的 `{2,4}` 容器。

### 用打印观察执行时机

```cpp
#include <iostream>
#include <ranges>
#include <vector>

int main() {
    std::vector<int> numbers{1, 2, 3, 4};

    auto view = numbers
        | std::views::filter([](int x) {
            std::cout << "filter: " << x << '\n';
            return x % 2 == 0;
        })
        | std::views::transform([](int x) {
            std::cout << "transform: " << x << '\n';
            return x * x;
        });

    std::cout << "view constructed\n";

    for (int x : view)
        std::cout << "output: " << x << '\n';
}
```

在常见实现上可以观察到类似：

```text
view constructed
filter: 1
filter: 2
transform: 2
output: 4
filter: 3
filter: 4
transform: 4
output: 16
```

> [!important] 不要把上面这个调用顺序当成绝对保证
> `filter_view` 可能缓存初始满足条件的位置；迭代器递增时可能提前搜索下一个元素；`transform_view` 通常不会缓存每一个转换结果，重复解引用可能重复执行转换。对有副作用的谓词要格外谨慎（标准对修改元素以及谓词稳定性存在要求）。应把 Views 理解为**按需访问数据的适配器**，而不是承诺特定打印顺序的执行引擎。

### 13.1 View 没有自动存储最终结果

```cpp
auto result = v | std::views::transform([](int x) {
    return x * 2;
});
```

构造 `result` 不表示现在有一个新的 `std::vector` 保存 `{2,4,6,...}`。

而且，若 View 是引用原容器的，后续对原容器进行影响迭代器有效性的修改，可能使 View 的使用失效。**View 的生命周期/所有权规则要具体看所用适配器与底层范围。**

### 13.2 Views 与 Python Generator 的类比

Python 中的生成器表达式：

```python
squares = (x * x for x in numbers if x % 2 == 0)
```

C++20：

```cpp
auto squares = numbers
    | std::views::filter([](int x) { return x % 2 == 0; })
    | std::views::transform([](int x) { return x * x; });
```

二者都能表达“逐步筛选与转换、按需获取结果”，但其对象模型与迭代器能力不同，不能机械等同。

## 14. 将 View 的结果真正保存下来

如果需要独立的结果容器，C++17/20 可使用：

```cpp
std::vector<int> out;
for (int x : squares)
    out.push_back(x);
```

C++23 支持时：

```cpp
#include <ranges>
#include <vector>

auto out = squares | std::ranges::to<std::vector<int>>();
```

注意编译器选项 `-std=c++23` 并不保证所安装的标准库已经实现 `std::ranges::to`。

## 15. Ranges / Views 何时值得使用？

- **简单一次性计算：** 直接 `for` 循环往往最清楚。
- **需要组合多个操作：** `filter | transform | take` 便于表达处理链。
- **数据较大、不希望构造中间容器：** Views 可以减少中间存储和分配。
- **性能关键循环：** 仍应基准测试；不应笼统认定 Views 一定更快。数据布局、缓存、向量化和编译器优化都会影响实际性能。

> [!tip] 对数值计算的联系
> 懂得使用泛型算法、回调、谓词和 Views，能够帮助阅读现代 C++ 项目；但不必强行把每个数值循环重写成 Views。设计目标是**清晰、正确且性能可验证**。

---

# Part VI — 我的四道练习与修改记录

## 16. Exercise 1 — 三种 Lambda + findIf（先改错，最终通过）

**任务：** 给定：

```cpp
std::vector<int> values{12, 7, 19, 4, 25, 8, 31};
```

1. 第一个偶数；
2. 第一个大于运行时阈值 20 的元素；
3. 检查元素时累计 `sum`，遇到第一个大于 20 的元素停止。

### 最初写法与实际错误

```cpp
// 错误 A：把 x 当作 bool 条件，且存在未返回路径
[](int x) { if (x % 2 == 0) return x; }

// 错误 B：返回 int，未覆盖全部路径
[threshold](int x) { if (x > threshold) return x; }

// 错误 C：只在满足阈值时 ++sum，且 ++sum 不是累加数值
[threshold, &sum](int x) {
    if (x > threshold) {
        ++sum;
        return x;
    }
}
```

> [!warning] 这些不是仅仅“风格不够好”
> 无返回路径会导致非 `void` Lambda 执行时出现未定义行为；`return x` 可能因 0 被转为 `false` 而造成逻辑错误；`++sum` 不等于 `sum += x`。

### 修改后的最终版本（我的完成代码）

```cpp
#include <cassert>
#include <iostream>
#include <vector>

template <typename Iterator, typename Predicate>
Iterator findIf(Iterator first, Iterator last, Predicate pred) {
    for (auto it = first; it != last; ++it) {
        if (pred(*it))
            return it;
    }
    return last;
}

int main() {
    std::vector<int> values{12, 7, 19, 4, 25, 8, 31};

    // Task 1：不捕获
    auto it1 = findIf(values.begin(), values.end(),
        [](int x) { return x % 2 == 0; });
    assert(it1 != values.end());
    assert(*it1 == 12);

    // Task 2：值捕获
    int threshold = 20;
    auto it2 = findIf(values.begin(), values.end(),
        [threshold](int x) { return x > threshold; });
    assert(it2 != values.end());
    assert(*it2 == 25);

    // Task 3：混合捕获与副作用
    int sum = 0;
    auto it3 = findIf(values.begin(), values.end(),
        [threshold, &sum](int x) {
            sum += x;
            return x > threshold;
        });
    assert(it3 != values.end());
    assert(*it3 == 25);
    assert(sum == 12 + 7 + 19 + 4 + 25); // 67

    std::cout << "All tests passed!\n";
}
```

**关键体会：** `findIf` 是“找到即退出”的算法，所以第三题只累计：

```text
12 → 7 → 19 → 4 → 25（停止）
sum = 12 + 7 + 19 + 4 + 25 = 67
```

后面的 `8` 和 `31` 不会被检查。

---

## 17. Exercise 2 — ThresholdPredicate Functor（一次完成）

**自己写出的版本：**

```cpp
class ThresholdPredicate {
private:
    int threshold_;

public:
    explicit ThresholdPredicate(int threshold)
        : threshold_(threshold) {};

    bool operator()(int value) const {
        return value > threshold_;
    }
};
```

**结果：** 逻辑与语法都正确。构造函数后多出的独立 `;` 可以省略：

```cpp
explicit ThresholdPredicate(int threshold)
    : threshold_(threshold) {}
```

实际调用：

```cpp
std::vector<int> values{12, 7, 19, 4, 25, 8, 31};

auto it = findIf(values.begin(), values.end(), ThresholdPredicate{20});
assert(it != values.end() && *it == 25);
```

**本题串起的旧知识：**

- L7：类、private 成员、构造函数初始化列表、`explicit`、`const` 成员函数、运算符重载；
- L9：`Predicate` 作为模板类型参数；
- L10：类对象作为可调用的谓词交给 `findIf`。

与 Lambda：

```cpp
int threshold = 20;
auto pred = [threshold](int x) { return x > threshold; };
```

效果相近：闭包状态 + 调用运算符。区别在类型命名、定义方式、可读性和复用方式等。

---

## 18. Exercise 3 — Functor/Lambda 的绝对值排序（一次完成）

**我写的代码：**

```cpp
class AbsLess {
public:
    bool operator()(int a, int b) {
        return std::abs(a) < std::abs(b);
    }
};

int main() {
    std::vector<int> a{-10, 3, -2, 7, -5, 1};
    std::vector<int> b = a;

    std::sort(a.begin(), a.end(), AbsLess{});

    std::sort(b.begin(), b.end(), [](int a, int b) {
        return std::abs(a) < std::abs(b);
    });

    std::vector<int> expected{1, -2, 3, -5, 7, -10};
    assert(a == expected);
    assert(b == expected);
}
```

**结果：** 测试数据下正确，Functor 与 Lambda 两种方式均能完成自定义排序。

**建议改进：** 把 `operator()` 声明为 `const`（本题不读取/修改可变状态）：

```cpp
bool operator()(int a, int b) const {
    return std::abs(a) < std::abs(b);
}
```

**延伸问题：** `-3` 与 `3` 的绝对值相同，会被比较器视为等价；`std::sort` 不保证等价元素相对顺序。可使用 `std::stable_sort` 或增加第二排序关键字。

---

## 19. Exercise 4 — C++20 Views 管道（一次完成）

**我写的代码：**

```cpp
#include <iostream>
#include <ranges>
#include <vector>

int main() {
    std::vector<int> numbers{
        1, 2, 3, 4, 5, 6, 7, 8, 9, 10
    };

    auto result = numbers
        | std::views::filter([](int a) {
            return a % 2 == 0;
        })
        | std::views::transform([](int a) {
            return a * a;
        });

    for (int x : result)
        std::cout << x << ' ';
}
```

输出：

```text
4 16 36 64 100
```

**我的理解：** 创建 View 时，操作被组合起来；当迭代器需要元素时才逐步执行过滤与平方。

**学习中继续追问：** 是否逐元素执行？结论见第 13 节：通常逐个推进、处理交错执行；但调用时机受适配器内部迭代/缓存机制影响，不能依赖固定的副作用顺序。

---

# Part VII — 易错点、复习、自测

## 20. 我的错误速查表

| 误区或错误代码 | 问题 | 正确原则 |
|---|---|---|
| `if (x % 2 == 0) return x;` | 非零整数真假混淆；未返回路径 UB | `return x % 2 == 0;` |
| `if (x > threshold) return x;` | 应返回判断而不是数值；未返回路径 UB | `return x > threshold;` |
| `if (x > threshold) { ++sum; ... }` | 只统计命中次数，不是检查元素之和 | 每次先 `sum += x`，再判断 |
| 所有变量都用 `[&]` | 生命周期与隐式副作用不清晰 | 优先明确捕获：`[threshold, &sum]` |
| 把 Lambda 理解为“普通函数的新写法” | 忽略闭包对象的状态与独特类型 | Lambda 通常产生闭包对象，可近似看成 Functor |
| 对 Functor 对象写 `obj(5)` 感到奇怪 | 没想到 `operator()` | 对象定义 `operator()` 即可调用 |
| `std::sort` 比较器返回较小数字 | 接口不匹配 | 返回“a 是否应排在 b 前面”的布尔条件 |
| 比较器使用 `a <= b` | 不满足严格弱序 | 常用 `<` 或 `>`，并正确处理等价关系 |
| `std::transform` 输出到空 `out.begin()` | 没有合法输出元素空间 | 先 `resize`，或使用 `back_inserter` |
| 创建 View 就认为已产生新 vector | 误解惰性求值 | View 是适配访问方式，通常不自动实体化 |
| 认为 `filter` 必先扫完整输入 | 误解管道式惰性执行 | 通常按需求逐元素推进 |
| 认为 `transform` 结果必被缓存 | 误解迭代时计算 | 可能重复调用变换操作 |

## 21. 常用接口速查

```cpp
// C++17
[](int x) { return x % 2 == 0; }

[threshold](int x) { return x > threshold; }

[threshold, &sum](int x) {
    sum += x;
    return x > threshold;
}

struct Less {
    bool operator()(int a, int b) const {
        return a < b;
    }
};

std::find_if(v.begin(), v.end(), pred);
std::count_if(v.begin(), v.end(), pred);
std::sort(v.begin(), v.end(), comp);
std::transform(v.begin(), v.end(), out.begin(), func);

// C++20
std::ranges::find(v, value);

auto view = v
    | std::views::filter(pred)
    | std::views::transform(func);
```

### 21.1 编译命令

```bash
# Lambda/Functor/传统 STL
 g++ -std=c++17 -Wall -Wextra -Wpedantic -Werror main.cpp -o main

# Ranges / Views
 g++ -std=c++20 -Wall -Wextra -Wpedantic -Werror main.cpp -o main
```

> [!note] `std::ranges::to` 不属于 C++20
> 如果要使用 `std::ranges::to<std::vector<int>>()`，至少需要支持该特性的 C++23 标准库；仅切换编译选项不一定足够。

---

## 22. 我的掌握情况

- [x] 能解释 Predicate 与“返回 bool 的普通函数”之间的关系。
- [x] 能实现接受 Predicate 的函数模板 `findIf`。
- [x] 知道 `[]`、`[x]`、`[&x]`、`[x, &y]` 的区别。
- [x] 能避免谓词缺少 `return` 和错误返回 `x`。
- [x] 能正确使用副作用 + 引用捕获，但知道其风险。
- [x] 能自己定义带状态的 Functor，以及 `const operator()`。
- [x] 理解 Lambda 是具有独特闭包类型的可调用对象。
- [x] 能分别用 Functor 和 Lambda 为 `std::sort` 提供比较器。
- [x] 知道排序比较器中“等价”不等于普通数值相等。
- [x] 能使用 `std::views::filter | std::views::transform`。
- [x] 理解惰性计算通常按需推进，而非立即完整生成新容器。

## 23. 自测题（Obsidian 可折叠）

### Q1 — 为什么这段 Lambda 有危险？

```cpp
int threshold = 20;
auto pred = [&threshold](int x) { return x > threshold; };
```

> [!question]- 答案
> 语法和功能都正确，但闭包持有对原变量 `threshold` 的引用。若闭包被保留得比 `threshold` 更久，调用时引用可能悬空。在本地立即使用通常没问题；延迟回调或返回闭包时应特别注意。若只需保存阈值，`[threshold]` 更简单。

### Q2 — `std::find_if` 的 Lambda 应返回什么？

```cpp
[](int x) { if (x % 2 == 0) return x; }
```

> [!question]- 答案
> 这不是可靠谓词：`0` 会变为 `false`，且其他执行路径没有返回值。应直接写 `[](int x) { return x % 2 == 0; }`。

### Q3 — 为什么 Functor 的对象可以写成 `p(42)`？

> [!question]- 答案
> 因为类定义了 `operator()(int)`，所以 `p(42)` 等价于调用 `p.operator()(42)`；可以把捕获状态存入对象成员中。

### Q4 — 为什么 `std::sort(v.begin(),v.end(),comp)` 不能随意用 `<=`？

> [!question]- 答案
> `std::sort` 要求比较器满足严格弱序，而 `comp(a,a)` 必须为 `false`。`a <= a` 为 `true`，违反了这一要求。

### Q5 — 创建 View 后，底层数据是否立即被整体处理？

> [!question]- 答案
> 通常不会。`filter` / `transform` 适配器组合成一个 View；真正开始迭代时才按需筛选与变换。具体调用时机、缓存和重复计算不应依赖固定执行序列。

### Q6 — 为什么同一个 `findIf` 可以接受函数指针、Functor、Lambda？

> [!question]- 答案
> `Predicate` 是一个模板参数，由调用点推导。只要具体对象支持相应的调用形式 `pred(*it)` 并能用于 `if` 判断，就可以实例化算法；不要求传入参数具有同一个具体类型。

---

## 24. 最终总结与下讲准备

**本讲最重要的三件事：**

1. **Predicate / Callable 是接口思想。** 接收者关心如何调用，而不是要求传入具体某个函数。
2. **Lambda / Functor 是对象思想。** 把状态与可调用行为绑定；捕获语义与生命周期不可忽视。
3. **STL Algorithms / Views 是组合思想。** 不同算法与处理步骤通过可调用对象拼接，实现更明确、更可复用的数据处理流程。

> [!success] 本讲完成
> 四道练习全部完成。其中 Exercise 1 先纠正了 Predicate 返回值与求和逻辑；Exercise 2、3、4 的主要实现一次正确。对 Views 的“逐元素执行还是整批执行”进行了进一步澄清。

**下讲：** 继续 Stanford CS106L 的下一份讲义。阅读新章节时，先回顾 `operator()`、捕获、标准算法接口与临时对象的生命周期。
