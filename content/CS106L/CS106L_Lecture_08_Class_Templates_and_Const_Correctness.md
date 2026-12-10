---
title: "CS106L Lecture 8 — Class Templates and Const Correctness"
aliases:
  - "CS106L L8 模板类与 const 正确性"
  - "CS106L Lecture 8"
course: "Stanford CS106L Fall 2026"
lecture: 8
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-08-TemplateClasses.pdf"
tags:
  - cpp
  - CS106L
  - Cpp17
  - templates
  - class-templates
  - const-correctness
  - const-overloading
  - array
  - pointers
  - iterators
  - cpp-practice
  - programming-notes
status: completed-and-reviewed
---

# CS106L Lecture 8 — Class Templates and Const Correctness

> [!info] 课程信息与阅读约定
> - **课程：** Stanford CS106L · Fall 2026 · 课程文件编号 Lecture 08。
> - **原讲义：** [2026Fall-08-TemplateClasses.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-08-TemplateClasses.pdf)，**73 页**。封面实际印着 **“Lecture 9: Template Classes”**，与文件编号不同；这里统一称 **L8**，以便和自己的学习顺序衔接。
> - **两大主题：** Class Templates（类模板）与 Const Correctness（常量正确性）。最后引出下次的 Template Functions（函数模板）。
> - **实践进度：** 已完成 `PairBox<T>` 与综合练习 `FixedArray<T, N>`；本笔记保留实际错误、修正原因以及可编译的最终版本。
> - **标准：** 示例以 **C++17** 为准。`std::span` 属于 C++20，仅作为拓展提及。
> - **标记：** “讲义”指 PDF 主要内容；“拓展/实践”是结合本次编程与追问补充，不代表讲义逐页覆盖该知识。

> [!abstract] 核心思想
> **模板**把“使用何种类型/编译期大小”变成参数，让同一份实现被不同类型复用；**`const` 正确性**把“能否修改”写进接口，通过 `const` 成员函数、返回类型与重载，维护对象的只读承诺。

**前置课程：** [[CS106L_Lecture_05_Containers|L5 Containers]] · [[CS106L_Lecture_06_Iterators_and_Pointers|L6 Iterators & Pointers]] · [[CS106L_Lecture_07_Classes_Inheritance_and_Virtuality|L7 Classes & Virtuality]]  
**后续课程：** Lecture 9 · Template Functions（待学习）。

---

## 0. 原始 PDF 的章节地图

> [!note] 页码
> 下表使用 **PDF 阅读器显示的第 1–73 页**（不是从 0 开始的内部索引）。少量动画过渡页被合并归类。

| PDF 页码（约） | 内容 | 本讲需要回答的问题 |
|---|---|---|
| 1–14 | 动机：`IntVector`、`DoubleVector`、`StringVector` 的重复实现 | 能否保留实现逻辑，仅替换类型？ |
| 15–20 | Template Classes、`template<typename T>`、实例化 | `Vector<int>` 与 `Vector<double>` 如何产生？ |
| 21–24 | 模板与具体类型的区别 | 为什么 `Vector<double>` 不能传给接收 `Vector<int>` 的函数？ |
| 25–28 | 课堂问题与模板实现常见陷阱的引入 | 为什么模板实现不能直接照搬普通类？ |
| 29–31 | 类外成员定义：`template<typename T>` + `Vector<T>::` | 如何在类外定义模板成员函数？ |
| 32–35 | 模板实现的文件组织 | 为什么头文件通常需要让模板定义可见？ |
| 36–40 | `typename` / `class`、课堂练习与切换 | 两者在模板类型参数中是否等价？ |
| 41–53 | `const` 成员函数、`this`、Const Interface | 为什么 `const Vector<T>&` 不能调用普通成员函数？ |
| 54–60 | `at()` 的问题、`const T&`、Const Overloading | 如何同时支持只读访问和修改元素？ |
| 61–66 | `const_cast` | “去除 const”到底允许什么？ |
| 67–70 | `mutable` 与调试场景 | 为什么某些辅助状态可以在 const 语境下更新？ |
| 71–73 | 总结与 Next Time | 下一讲为什么转向函数模板？ |

---

# Part I — Class Templates（类模板）

## 1. 为什么需要模板？从三份 Vector 到一份 Vector<T>

### 1.1 重复代码的问题

假设要储存不同类型的数据：

```cpp
class IntVector {
public:
    void push_back(const int& value);
    int& at(std::size_t index);
};

class DoubleVector {
public:
    void push_back(const double& value);
    double& at(std::size_t index);
};
```

两个类的操作逻辑相同，变化的仅是元素类型。为 `std::string`、用户自定义类型再复制一份代码，会带来维护成本与重复错误。

**目标：保留相同逻辑，把类型抽象出来。**

```cpp
#include <cstddef>

template <typename T>
class VectorLike {
public:
    void push_back(const T& value);
    T& at(std::size_t index);
};
```

- `template <typename T>`：定义一个**类型模板参数** `T`。
- `VectorLike`：**类模板**；不是一个具体类型。
- `VectorLike<int>`：以 `int` 实例化得到的**具体类型**。
- `VectorLike<double>`：另一个不同的具体类型。

> [!important] Template ≠ Type
> `VectorLike` 是模板；`VectorLike<int>` 是类型。`VectorLike<int>` 和 `VectorLike<double>` 互不相同，即使都来自同一份类模板。

### 1.2 Template Instantiation（模板实例化）

```cpp
std::vector<int> integers;
std::vector<double> doubles;
std::vector<std::string> words;
```

编译器根据实际使用的模板实参，检查并实例化相应模板代码。这可以理解为“根据模板生成特定类型的实现”，但**并不等于简单的文本替换**；编译器仍然进行类型检查，且不必对每个实例化立即生成所有成员函数代码。

嵌套模板也合法：

```cpp
std::vector<std::vector<int>> matrix;
```

### 1.3 为什么不同实例化不能随意互换？

```cpp
void printInts(const std::vector<int>& values);

std::vector<double> ds{1.0, 2.0};
// printInts(ds);  // 编译失败：不是 std::vector<int>
```

单个 `double` 有机会转换为 `int`，**不代表整个 `std::vector<double>` 会自动转换为 `std::vector<int>`**。

### 1.4 类型别名并不会创造新类型（联系 L2）

```cpp
using Count = int;        // Count 与 int 是同一类型
```

这与 `PairBox<int>`、`PairBox<double>` 是两个不同的类型完全不同。

---

## 2. 写出自己的模板类：PairBox<T>

两个数据成员都使用类型参数 `T`：

```cpp
template <typename T>
class PairBox {
private:
    T first_;
    T second_;
public:
    PairBox(const T& first, const T& second);
    const T& first() const;
    const T& second() const;
    void setFirst(const T& value);
    void setSecond(const T& value);
};
```

使用时：

```cpp
PairBox<int> numbers{10, 20};
PairBox<std::string> names{"Alice", "Bob"};
```

成员函数中写 `T`，在 `PairBox<int>` 中就代表 `int`，在 `PairBox<std::string>` 中就代表 `std::string`。

> [!tip] 为什么常使用 `const T&` 传参？
> 对于大对象避免不必要的复制，且不允许函数通过该引用修改调用者的数据。对于极小的基本类型，按值传递也可能更合适；这里统一使用引用是为了练习泛型接口设计，不是说所有 `T` 都必须用引用传参。

---

## 3. 模板类的类外成员函数定义（讲义 29–31 页）

这部分与 L7 的 `Counter.cpp` 最直接相关。

普通类：

```cpp
int Counter::getValue() const {
    return value_;
}
```

模板类：

```cpp
template <typename T>
const T& PairBox<T>::first() const {
    return first_;
}
```

两个必不可少的部分：

1. **每个类外的模板成员函数定义前**，都要有 `template <typename T>`。
2. 成员作用域用 `PairBox<T>::`，而不是裸 `PairBox::`。

构造函数同样如此：

```cpp
template <typename T>
PairBox<T>::PairBox(const T& first, const T& second)
    : first_(first), second_(second) {}
```

非类型模板参数时需要一起写出：

```cpp
template <typename T, std::size_t N>
std::size_t FixedArray<T, N>::size() const {
    return N;
}
```

> [!warning] 常见编译错误
> `T& PairBox::first()`：缺 `template<typename T>` / 缺 `PairBox<T>`。
> `T& FixedArray<T>::at(...)`：如果类模板同时需要 `T` 和 `N`，不能漏写 `<T, N>`。

---

## 4. 为什么模板常写在头文件 / .tpp？（讲义 32–35 页）

### 4.1 普通类 vs. 模板

普通类常见组织：

```text
Counter.h    // 声明
Counter.cpp  // 非模板函数定义，可独立编译
main.cpp
```

模板类常见组织：

```text
PairBox.h    // 声明 + include PairBox.tpp
PairBox.tpp  // 模板成员函数定义
main.cpp
```

因为编译器实例化 `PairBox<int>` 的相关成员函数时，需要在实例化语境中看到这些模板的定义（或者链接到已提供的相应显式实例化）。

**推荐组织：**

```cpp
// PairBox.h
#pragma once
#include <cstddef>

template <typename T>
class PairBox {
    // 声明...
};

#include "PairBox.tpp"  // 使模板定义可见
```

```cpp
// PairBox.tpp
// 这里放模板成员函数的定义；通常不再 #include "PairBox.h"
```

```cpp
// main.cpp
#include "PairBox.h"
```

编译：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic main.cpp -o main
```

**`.tpp` 是代码组织习惯，不是特殊的 C++ 语言关键字。** 也可以把所有模板定义直接写在 `.h` 中；更高级的替代方案还有显式实例化与 C++20 modules（不属于本讲）。

> [!warning] 个人实践中发生的错误
> 初版 `PairBox.h` 没有 `#include "PairBox.tpp"`，反而在 `.tpp` 开头写 `#include "PairBox.h"`。若 `main.cpp` 只包含 `.h`，使用方看不到模板定义，可能出现链接错误（undefined reference）。改成 **`.h` 包含 `.tpp`** 后解决。

### 4.2 Header Self-Contained（头文件自包含）

使用 `std::size_t` 的头文件应该自己包含 `<cstddef>`：

```cpp
#include <cstddef>
```

使用 `std::out_of_range` 的实现文件需要 `<stdexcept>`：

```cpp
#include <stdexcept>
```

不要依靠其他地方“碰巧”已经包含某个标准头文件。

---

## 5. `typename` 与 `class`（讲义 36–38 页）

在**模板类型参数声明**中，下面写法等价：

```cpp
template <typename T>
class Box {};

template <class T>
class AnotherBox {};
```

多参数也一样：

```cpp
template <typename K, typename V>
class Dictionary {};
```

这里统一使用 `typename`，因为含义更直观。不过 `typename` 和 `class` 并非在所有 C++ 上下文中都可互换。

---

# Part II — Const Correctness（常量正确性）

## 6. `const` 成员函数：保护对象的承诺（讲义 41–49 页）

```cpp
class Counter {
    int value_ = 0;
public:
    int getValue() const { return value_; }
    void increment() { ++value_; }
};
```

当调用者拿到只读引用时：

```cpp
void print(const Counter& c) {
    std::cout << c.getValue(); // OK
    // c.increment();         // 编译错误
}
```

在 `const` 成员函数中，当前对象（通过 `this` 访问）被视为 `const`：

```cpp
Counter*       // 普通成员函数的 this 类型，可近似这样理解
const Counter* // const 成员函数的 this 类型
```

> [!important] 两个位置的 `const` 不同
> ```cpp
> const T& first() const;
> //  ^           ^
> //  |           +-- 承诺此成员函数不通过 this 修改普通成员状态
> //  +-------------- 返回只读元素引用
> ```

`const` 成员函数在声明与类外定义中都要写 `const`；只在头文件中写 `const`，定义时漏掉，会导致签名不匹配。

### 6.1 Const Interface

对象的 **Const Interface** 是它处于 `const` 访问路径下允许调用的成员接口集合（包括符合条件的 `const` 成员函数）。

```cpp
const Counter c{};

c.getValue();  // OK
// c.increment(); // 编译失败
```

**“成员函数体看起来没修改状态”并不能替代签名里的 `const` 承诺。** 编译器根据函数声明、对象表达式的 cv 限定检查调用是否合法。

---

## 7. Const Overloading（讲义 54–60 页，本讲重点）

### 7.1 只写 `T& at(...) const` 有什么危险？

```cpp
T& at(std::size_t index) const;
```

调用者拿到 `const` 容器，却可能通过返回的**可修改引用**改变元素：

```cpp
void dangerous(const SomeContainer<int>& c) {
    c.at(0) = 42; // 如果 at 返回 int&，就允许这种赋值
}
```

这不符合一个普通值语义容器的只读接口设计。

### 7.2 只写 `const T& at(...) const` 为什么也不够？

```cpp
const T& at(std::size_t index) const;
```

这样 `const` 对象只读没有问题，但非 `const` 对象也只能获得 `const T&`：

```cpp
SomeContainer<int> c;
// c.at(0) = 42; // 编译错误
```

### 7.3 正确解决方案：两个重载

```cpp
T& at(std::size_t index);
const T& at(std::size_t index) const;
```

| 对象表达式 | 重载选择 | 返回类型 | 能否 `at(0) = 42` |
|---|---|---|---|
| 非 `const` 对象 `obj` | `at(...)` | `T&` | 可以 |
| `const` 对象或引用 `cobj` | `at(...) const` | `const T&` | 不可以 |

编译器**不是根据返回类型来重载**；这里能重载，是因为成员函数结尾的 `const` 不同。重载决议通常在编译期完成，不是 `virtual` 的运行期动态派发。

### 7.4 同一个对象，可以有不同访问权限

```cpp
PairBox<int> p{10, 20};
const PairBox<int>& cp = p;

p.at(0) = 100;        // OK：经可修改接口访问
// cp.at(0) = 200;    // 编译错误：经只读接口访问
```

这里 `p` 与 `cp` 指向同一个底层对象。区别是**表达式的 const 限定**，不是对象在内存中突然换了一份。

---

## 8. `T&`、`const T&`、`T*`、`const T*`（联系 L3/L6）

| 写法 | 是否能通过它修改被引用/指向的 `T`？ | 说明 |
|---|---|---|
| `T&` | 能 | 可修改引用 |
| `const T&` | 不能 | 只读引用 |
| `T*` | 能 | 指向可修改 `T` |
| `const T*` | 不能 | 指向只读 `T` |
| `T* const` | 能 | 指针本身不能重新指向别处 |
| `const T* const` | 不能 | 指针与所指对象均受限定 |

```cpp
int x = 10;
int y = 20;

const int* p = &x;
p = &y;      // OK：修改指针指向
// *p = 42; // 错误：不能经 p 修改 int

int* const q = &x;
*q = 42;    // OK：修改 x
// q = &y;  // 错误：q 本身不可重新赋值
```

### 8.1 Shallow Constness（浅层 const）：拓展

```cpp
class Data {
    int* ptr_;
public:
    explicit Data(int* ptr) : ptr_(ptr) {}

    void modify() const {
        *ptr_ = 100;  // 允许：ptr_ 指向的 int 不自动变 const
    }
};
```

普通成员函数末尾的 `const` 不会自动递归地将普通指针指向的数据也标记为 `const`。因此 **`const` 成员函数 + 返回 `T&`** 依然可能让调用者修改外部数据。

不要把“`const` 对象不能修改”过度理解为“它可达的每一块内存都绝对不能变化”。

---

## 9. `const_cast`（讲义 62–66 页）

```cpp
int x = 10;
const int& readOnly = x;
int& editable = const_cast<int&>(readOnly);
editable = 20; // 合法：x 本来不是 const 对象
```

但：

```cpp
const int x = 10;
const int& readOnly = x;
int& editable = const_cast<int&>(readOnly);
// editable = 20; // 未定义行为：试图修改本来就是 const 的对象
```

> [!danger] 实践规则
> `const_cast` 只是调整访问表达式的 cv 限定；**不能把修改真正 `const` 对象的行为变成合法行为**。除兼容特殊旧接口等少数情况，普通代码应避免使用。

---

## 10. `mutable` 与 Logical Constness（讲义 67–69 页）

`mutable` 允许被标注的非静态数据成员在 `const` 语境中修改：

```cpp
class Counter {
private:
    int value_ = 0;
    mutable int readCount_ = 0;

public:
    int getValue() const {
        ++readCount_;  // 合法
        return value_;
    }

    int getReadCount() const { return readCount_; }
};
```

适用于缓存、调试计数、某些不改变对外主要语义的内部状态，称为**逻辑常量性（Logical Constness）**的典型应用。

- 不要把 `mutable` 用作“让所有成员都能在 const 方法中改”的捷径。
- `mutable` **不保证线程安全**，并发访问仍需同步机制。

---

# Part III — 本次练习：PairBox<T>（已完成）

## 11. 练习要求与接口

一个模板类保存两个 `T`，提供两个 Getter/Setter，并支持 `at(0)`、`at(1)` 的只读与可修改访问；非法索引抛 `std::out_of_range`。

```text
PairBox/
├── PairBox.h
├── PairBox.tpp
└── main.cpp
```

### 11.1 最终正确的 `PairBox.h`

```cpp
#pragma once

#include <cstddef>

template <typename T>
class PairBox {
private:
    T first_;
    T second_;

public:
    PairBox(const T& first, const T& second);

    const T& first() const;
    const T& second() const;

    T& at(std::size_t index);
    const T& at(std::size_t index) const;

    void setFirst(const T& value);
    void setSecond(const T& value);
};

#include "PairBox.tpp"
```

### 11.2 最终正确的 `PairBox.tpp`

```cpp
#include <stdexcept>

template <typename T>
PairBox<T>::PairBox(const T& first, const T& second)
    : first_(first), second_(second) {}

template <typename T>
const T& PairBox<T>::first() const {
    return first_;
}

template <typename T>
const T& PairBox<T>::second() const {
    return second_;
}

template <typename T>
void PairBox<T>::setFirst(const T& value) {
    first_ = value;
}

template <typename T>
void PairBox<T>::setSecond(const T& value) {
    second_ = value;
}

template <typename T>
T& PairBox<T>::at(std::size_t index) {
    if (index >= 2) {
        throw std::out_of_range("PairBox index out of range");
    }
    return index == 0 ? first_ : second_;
}

template <typename T>
const T& PairBox<T>::at(std::size_t index) const {
    if (index >= 2) {
        throw std::out_of_range("PairBox index out of range");
    }
    return index == 0 ? first_ : second_;
}
```

### 11.3 测试 `main.cpp`

```cpp
#include "PairBox.h"

#include <cassert>
#include <iostream>
#include <stdexcept>
#include <string>

int main() {
    PairBox<int> a{10, 20};
    assert(a.first() == 10);
    assert(a.second() == 20);

    a.setFirst(100);
    a.setSecond(200);
    assert(a.first() == 100);
    assert(a.second() == 200);

    a.at(0) = 123;
    assert(a.first() == 123);

    const PairBox<int>& ca = a;
    assert(ca.at(0) == 123);
    // ca.at(0) = 999;  // 必须编译失败

    PairBox<std::string> b{"Alice", "Bob"};
    b.setSecond("Charlie");
    assert(b.second() == "Charlie");

    const PairBox<double> c{3.14, 2.71};
    assert(c.first() == 3.14);
    assert(c.at(1) == 2.71);

    bool thrown = false;
    try {
        a.at(2);
    } catch (const std::out_of_range&) {
        thrown = true;
    }
    assert(thrown);

    std::cout << "PairBox tests passed!\n";
}
```

### 11.4 你的真实错误与更正

> [!bug] 错误 1：`||` 造成条件永远为真
> 初版：
> ```cpp
> if (index != 0 || index != 1)
>     throw std::out_of_range("Out of range");
> ```
> 任何整数都不可能同时等于 0 和 1，因此至少有一个 `!=` 为真；整个 `||` 永远成立。
> 
> 正确写法：
> ```cpp
> if (index != 0 && index != 1) { /* 越界 */ }
> // 或：index 为 size_t 且只允许 0、1 时
> if (index >= 2) { /* 越界 */ }
> ```

> [!bug] 错误 2：只写 `const T& at(...) const`
> 只读版本能通过 `const` 对象读元素，却不允许普通对象执行 `p.at(0) = 100`。最后补齐两个重载。

> [!bug] 错误 3：模板实现包含方向
> 原本 `.tpp` 包含 `.h`，但 `.h` 没有包含 `.tpp`。对使用 `PairBox<int>` 的编译单元来说，模板定义不可见。最后把 `#include "PairBox.tpp"` 放在 `.h` 末尾。

> [!tip] 不是错误的写法
> ```cpp
> if (!index) return first_;
> ```
> 在这里等价于 `if (index == 0)`，完全合法；改为 `index == 0` 只是让代码更清晰。

---

# Part IV — 综合练习：FixedArray<T, N>（已完成）

## 12. 从“类型参数”进阶到“非类型模板参数”

```cpp
template <typename T, std::size_t N>
class FixedArray {
    T data_[N];
};
```

- `T`：**类型模板参数**，如 `int`、`double`、`std::string`。
- `N`：**非类型模板参数**，代表**编译期确定**的数组长度。

```cpp
FixedArray<int, 5> a;
FixedArray<int, 10> b;
```

两者是不同类型，并且 `FixedArray<int, 5>` 内部的 `data_` 类型是 `int[5]`。

本次练习约定 `N > 0`，并且元素类型 `T` 支持相应的值初始化和赋值操作。

### 12.1 完整的 `FixedArray.h`

```cpp
#pragma once

#include <cstddef>

template <typename T, std::size_t N>
class FixedArray {
    static_assert(N > 0, "FixedArray requires N > 0");

private:
    T data_[N];

public:
    FixedArray();

    std::size_t size() const;

    T& at(std::size_t index);
    const T& at(std::size_t index) const;

    void fill(const T& value);

    T* begin();
    T* end();

    const T* begin() const;
    const T* end() const;
};

#include "FixedArray.tpp"
```

### 12.2 完整的 `FixedArray.tpp`

```cpp
#include <stdexcept>

template <typename T, std::size_t N>
FixedArray<T, N>::FixedArray()
    : data_{} {}

template <typename T, std::size_t N>
std::size_t FixedArray<T, N>::size() const {
    return N;
}

template <typename T, std::size_t N>
T& FixedArray<T, N>::at(std::size_t index) {
    if (index >= size()) {
        throw std::out_of_range("FixedArray index out of range");
    }
    return data_[index];
}

template <typename T, std::size_t N>
const T& FixedArray<T, N>::at(std::size_t index) const {
    if (index >= size()) {
        throw std::out_of_range("FixedArray index out of range");
    }
    return data_[index];
}

template <typename T, std::size_t N>
void FixedArray<T, N>::fill(const T& value) {
    auto it = begin();
    while (it != end()) {
        *it = value;
        ++it;
    }
}

template <typename T, std::size_t N>
T* FixedArray<T, N>::begin() {
    return data_;
}

template <typename T, std::size_t N>
T* FixedArray<T, N>::end() {
    return data_ + N;
}

template <typename T, std::size_t N>
const T* FixedArray<T, N>::begin() const {
    return data_;
}

template <typename T, std::size_t N>
const T* FixedArray<T, N>::end() const {
    return data_ + N;
}
```

### 12.3 测试 `main.cpp`

```cpp
#include "FixedArray.h"

#include <cassert>
#include <iostream>
#include <stdexcept>
#include <string>

int main() {
    FixedArray<int, 5> a;
    assert(a.size() == 5);

    for (const auto& value : a) {
        assert(value == 0);
    }

    a.fill(10);
    a.at(2) = 100;

    assert(a.at(0) == 10);
    assert(a.at(2) == 100);

    int sum = 0;
    for (auto it = a.begin(); it != a.end(); ++it) {
        sum += *it;
    }
    assert(sum == 140);

    const FixedArray<int, 5>& ca = a;
    assert(ca.at(2) == 100);
    assert(*ca.begin() == 10);
    // *ca.begin() = 999; // 必须编译失败

    bool caught = false;
    try {
        a.at(10);
    } catch (const std::out_of_range&) {
        caught = true;
    }
    assert(caught);

    FixedArray<std::string, 3> names;
    names.fill("unknown");
    names.at(0) = "Alice";
    assert(names.at(0) == "Alice");
    assert(names.at(1) == "unknown");

    std::cout << "FixedArray tests passed!\n";
}
```

### 12.4 你初版的错误，以及为什么会出错

| 你当时写的代码 | 实质问题 | 正确写法 |
|---|---|---|
| `FixedArray(std::size_t Num) : data_(T[Num]) {}` | `.h` 声明是无参构造；`N` 已在编译期确定；数组不是这样初始化 | `FixedArray() : data_{} {}` |
| `return data_.size();` | `data_` 是原生数组 `T[N]`，没有 `.size()` 方法 | `return N;` |
| `at()` 只进行越界检查 | 返回类型是 `T&` / `const T&`，正常路径必须返回元素 | `return data_[index];` |
| `return data[index];` | `data` 不是成员名称；真正的名字是 `data_` | `return data_[index];` |
| `return &data_;` | 表达式类型为 `T (*)[N]`，不是 `T*` / `const T*` | `return data_;` |
| `end()` 用 `auto it = &data_; ++it` | `it` 指向整个数组；每次移动跳过一个完整数组 | `return data_ + N;` |
| `fill(const& T value)` | `const` 和引用符号位置错误 | `fill(const T& value)` |
| `.tpp` 中 `#include "FixedArray.h"` | 在 `.h` 已包含 `.tpp` 的设计中不需要反向包含 | `.h` 包含 `.tpp` |

> [!success] 完成情况
> 你的最后一版只剩三处局部笔误：两处 `data[index]` 应写成 `data_[index]`，以及 `const begin()` 的 `&data_` 应改为 `data_`。修正后，其余设计已经符合本题要求。

---

## 13. `data_`、`&data_[0]` 与 `&data_`：本次最大收获

假设：

```cpp
int data_[4] = {10, 20, 30, 40};
```

三个表达式的区别：

| 表达式 | 类型 | 代表什么 |
|---|---|---|
| `data_` | 数组表达式；在大多数相关表达式中衰变为 `int*` | 第一个元素的地址 |
| `&data_[0]` | `int*` | 第一个元素的地址 |
| `&data_` | `int (*)[4]` | **整个四元素数组**的地址 |

即使起始数值地址可能相同，它们的**指针算术单位不同**：

```cpp
int* p = data_;
auto q = &data_;

p + 1;  // 越过一个 int，指向 data_[1]
q + 1;  // 越过整个 int[4] 数组，指向整个数组的尾后位置
```

`q + 1` 可以形成尾后指针，但不能对它解引用。

所以：

```cpp
T* begin() { return data_; }
T* end()   { return data_ + N; }
```

`end()` 返回**尾后指针**，不是最后一个元素指针；可以用来比较，但不能 `*end()`。

### 13.1 const 成员函数中数组如何变成 const T*？

```cpp
const T* begin() const { return data_; }
```

当 `this` 指向 `const FixedArray` 时，数组元素通过该对象表达式被视为 `const T`，数组衰变后可以返回 `const T*`。**不需要写 `&data_`。**

---

## 14. Range-based for 为何能使用自定义容器？

只要 `FixedArray` 提供符合查找规则的 `begin()` 和 `end()`，就可以：

```cpp
FixedArray<int, 5> a;

for (const auto& value : a) {
    std::cout << value << '\n';
}
```

可以简化理解为：

```cpp
auto&& range = a;
auto it = range.begin();
auto last = range.end();

for (; it != last; ++it) {
    const auto& value = *it;
    std::cout << value << '\n';
}
```

> [!question] 你在课堂中回答的问题
> “`const auto& value : a` 自动使用类里定义的 `begin()`/`end()`，每个 `value` 是 `*it`。”——这个理解基本正确，**但哪一个重载被选择主要看容器对象 `a` 是否为 `const`，而不是循环变量 `value` 是否为 `const auto&`**。

对照：

```cpp
FixedArray<int, 5> a;
for (const auto& value : a) {
    // 调用非 const begin()/end()；value 自身仍只读
}

const FixedArray<int, 5> b;
for (const auto& value : b) {
    // 调用 const begin()/end()；value 只读
}
```

这正是 L6 迭代器、L7 类接口、L8 const 重载的综合应用。

---

## 15. 为什么 `std::cin >> n` 后不能 `FixedArray<int, n>`？

你当时问：“是因为 `cin` 存入之后 `n` 就不是 `size_t` 类型了吗？”

**不是。`n` 始终是 `std::size_t`。真正区别是：编译期常量 vs. 运行期值。**

### 15.1 三种写法比较

```cpp
constexpr std::size_t n1 = 5;
FixedArray<int, n1> a;  // 合法：编译期可求值

const std::size_t n2 = 5;
FixedArray<int, n2> b;  // 合法：这里也是整数常量表达式

std::size_t n3;
std::cin >> n3;
// FixedArray<int, n3> c; // 编译错误：运行期才知道 n3
```

即使这样也不行：

```cpp
std::size_t input;
std::cin >> input;
const std::size_t n = input;
// FixedArray<int, n> a; // 仍然错误：const 不代表编译期已知
```

- `const`：限制通过变量修改数据；不总是意味着常量表达式。
- `constexpr`：要求相应初始化在编译期满足常量表达式要求。
- 非类型模板参数 `N`：这里必须是适用于该模板参数的**编译期常量表达式**。

### 15.2 编译期容量 vs. 运行期大小

| 容器 | 类型是否含长度 | 何时确定长度 | 能否 resize |
|---|---|---|---|
| `FixedArray<T, N>` | 含 `N` | 编译期 | 否 |
| `std::array<T, N>` | 含 `N` | 编译期 | 否 |
| `std::vector<T>` | 不含元素数量 | 运行期 | 可以 |

```cpp
std::size_t n;
std::cin >> n;
std::vector<int> values(n); // OK，动态大小
```

**`FixedArray<int, 3>` 与 `FixedArray<int, 5>` 本质上是两个不同的具体类型；`std::vector<int>` 在大小变化前后仍是同一个类型。**

### 15.3 与科学计算的联系（拓展）

固定小维度（例如三维向量、固定阶数的小矩阵）适合固定长度表示；事件数量、网格单元总数、输入数据规模等经常要到运行期才能确定，常使用动态容器或其他专业数据结构。

- `FixedArray` 本题使用 `T data_[N]`，元素直接存储在对象内部；不需要为元素再做单独的堆分配。
- 这不意味着对象必然“在栈上”——它也可能是其他对象的成员或被动态分配。
- 大容量对象也可能导致栈空间压力，因此不应该凭“固定大小”就认定一定更高效。

---

## 16. FixedArray 的时间复杂度（复习 L5/L6）

| 操作 | 时间复杂度 | 理由 |
|---|---|---|
| `size()` | `O(1)` | 直接返回编译期参数 `N` |
| `at(i)` | `O(1)` | 一次边界判断与下标访问 |
| `begin()` / `end()` | `O(1)` | 返回指针或 `data_ + N` |
| `fill(value)` | `O(N)` | 每个元素赋值一次 |
| 默认构造 | 通常与需要初始化的元素数量相关 | `data_{}` 对每个元素执行初始化；成本由 `T` 决定 |

这是从抽象复杂度角度的估计；实际性能还受 `T` 的构造/赋值、优化器、内存布局等因素影响。

---

# Part V — 衔接下一讲：Function Templates

## 17. 为什么下一讲需要函数模板？

本次问答：

> [!quote] 你的回答
> “需要使用函数模板，因为如果我们修改了 a 和 b 的长度，就需要重新定义一个函数，非常麻烦。”

这个判断抓住了使用函数模板的直接动机：**逻辑相同，参数类型不同，不希望重复定义。**

例如下面两个类型不同：

```cpp
FixedArray<double, 3> a;
FixedArray<double, 5> b;
```

若写普通函数：

```cpp
double sum(const FixedArray<double, 3>& arr);
```

它不直接接受 `FixedArray<double, 5>`。

### 17.1 让 N 成为函数模板参数

```cpp
template <std::size_t N>
double sum(const FixedArray<double, N>& arr) {
    double result = 0.0;
    for (const auto& x : arr) {
        result += x;
    }
    return result;
}
```

这样编译器可以根据调用实参推导 `N`：

```cpp
sum(a); // 推导 N = 3
sum(b); // 推导 N = 5
```

### 17.2 更进一步：T 与 N 同时推导

```cpp
template <typename T, std::size_t N>
T sum(const FixedArray<T, N>& arr) {
    T result{};
    for (const auto& x : arr) {
        result += x;
    }
    return result;
}
```

此时 `T` 必须支持值初始化和 `+=`。

> [!note] 函数模板不是唯一选择
> 不同长度也可以通过**迭代器范围、指针加长度**等方式交给同一个普通函数处理；C++20 的 `std::span` 也提供另一种视图接口。但直接把 `FixedArray<T, N>` 作为参数时，函数模板是非常自然的解决方案。

---

# Part VI — 最小复习清单与自测

## 18. 本讲必会的 10 个知识点

- [x] `template <typename T>`：定义类模板。
- [x] `Box<T>`：带模板参数的具体类类型；`Box<int>` 与 `Box<double>` 不同。
- [x] 类外定义：`template<typename T>` + `Box<T>::method()`。
- [x] 模板声明与定义的组织：`.h` → `.tpp`。
- [x] `const T& method() const` 中前后两个 `const` 的区别。
- [x] `T& at(...)` 和 `const T& at(...) const` 的重载选择。
- [x] `std::size_t N` 作为非类型模板参数，必须编译期可确定。
- [x] 原生数组 `data_[N]` 没有 `.size()`；本题直接返回 `N`。
- [x] `data_` 与 `&data_` 的**指针类型和算术单位**不同。
- [x] 自定义 `begin()` / `end()` 后，容器可进行范围 `for` 遍历。

## 19. 三道自测题

### Q1 — const 重载选哪个？

```cpp
FixedArray<int, 3> a;
const FixedArray<int, 3>& ca = a;

for (const auto& x : a) { /* ... */ }
for (const auto& x : ca) { /* ... */ }
```

**问：** 两个循环各自调用哪一个 `begin()`？

> [!success]- 答案
> 第一个循环，`a` 是非 `const` 对象，调用 `T* begin()`；虽然 `x` 是 `const auto&`，但不会改变容器表达式的限定。第二个循环通过 `ca`（`const` 引用）访问，调用 `const T* begin() const`。

### Q2 — 哪个指针移动一个元素？

```cpp
int data[4]{1, 2, 3, 4};
auto p = data;
auto q = &data;
```

**问：** `p + 1`、`q + 1` 分别移动多远？

> [!success]- 答案
> `p` 的类型为 `int*`，`p+1` 移动一个 `int`，指向 `data[1]`；`q` 的类型为 `int (*)[4]`，`q+1` 移动整个 `int[4]` 数组的跨度，得到整个数组之后的位置。不能对尾后位置解引用。

### Q3 — 为什么 const 不等于编译期常量？

```cpp
std::size_t input;
std::cin >> input;
const std::size_t n = input;
// FixedArray<int, n> a;
```

**问：** `n` 明明是 `const std::size_t`，为何仍无法作为 `N`？

> [!success]- 答案
> 类型始终是 `std::size_t`，但值依赖运行期输入。`FixedArray<T,N>` 的非类型参数 `N` 在这里需要编译期常量表达式。`const` 限制修改，但不能将运行期输入变成编译期已知值。

---

## 20. 对自己的学习记录：真实进步与今后检查点

> [!success] 你已经能独立做的事情
> 1. 从零写出类模板并在 `.tpp` 中定义成员函数。
> 2. 主动使用 `const T&` 与成员函数末尾的 `const`。
> 3. 设计 `at()` 的 `const` / 非 `const` 重载及越界异常。
> 4. 组合固定大小数组、指针算术和 `begin/end`，让自定义容器兼容范围 `for`。
> 5. 理解 `FixedArray<T,N>` 中编译期参数与运行期大小的差别。

> [!warning] 下次写容器前的 6 项检查
> 1. `.h` 声明与 `.tpp` 定义的函数参数、`const` 是否完全对应？
> 2. 是否在模板类外定义前写了完整的 `template<...>`？
> 3. 返回成员变量时，名称是否正确（`data_` ≠ `data`）？
> 4. 返回 `T&` 的函数是否存在正常执行路径上返回引用的语句？
> 5. 数组首元素地址是否误写为 `&data_`？
> 6. `N` 是编译期模板参数，还是从 `std::cin` 得到的运行期变量？

---

## 21. 最后总结：从 L7 到 L9

| 课程 | 核心观念 | 你已经实现的项目 |
|---|---|---|
| L7：Classes / Inheritance | 封装、继承、虚函数 | Counter、BankAccount、SavingsAccount、Shape |
| **L8：Class Templates / Const Correctness** | **复用类型逻辑 + 设计只读接口** | **PairBox<T>、FixedArray<T,N>** |
| L9：Template Functions（下一讲） | 将相同算法泛化到不同类型/参数 | 即将学习：泛型 `sum`、模板实参推导等 |

**本讲真正值得记住的两句话：**

1. `template<typename T>` 让**类型**成为参数；`template<typename T, std::size_t N>` 还能让满足要求的**编译期值**成为参数。
2. `const` 不只是“不能改变量”：它会影响成员函数是否可调用、返回引用是否可写、迭代器提供怎样的访问权限。

**原始讲义：** [Stanford CS106L — 2026Fall-08-TemplateClasses.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-08-TemplateClasses.pdf)。
