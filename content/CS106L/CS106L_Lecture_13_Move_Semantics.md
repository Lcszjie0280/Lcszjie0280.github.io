---
title: "CS106L Lecture 13 — Move Semantics"
aliases:
  - "Stanford CS106L 移动语义"
course: "Stanford CS106L"
term: "Fall 2026"
lecture: 13
topics:
  - Move Semantics
  - Rvalue References
  - std::move
  - Rule of Five
  - RAII
  - Move-and-Swap
status: completed
tags:
  - cpp
  - cs106l
  - move-semantics
  - rvalue-reference
  - rule-of-five
  - obsidian-notes
---

# CS106L Lecture 13 — Move Semantics（移动语义）

> [!info] 课程来源与编号
> - **资料**：Stanford CS106L Fall 2026，PDF：[2026Fall-13-MoveSemantics.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-13-MoveSemantics.pdf)。
> - **编号差异**：课程文件名标注 `Lecture 13`，PDF 封面写的是 **Day 14: Move Semantics**（Preston Seay & Emily Ai）。本笔记沿用学习序列中的 Lecture 13。
> - **范围**：前半部分按 **原始 Slides（30 页）** 组织；`MiniVector` 的 Rule of Five、`std::exchange`、`noexcept`、自我移动赋值等属于**我们在课后的实战与必要补充**，并非讲义逐页展示的全部细节。
> - **前置笔记**：[[CS106L_Lecture_12_Special_Member_Functions]]、[[CS106L_Lecture_11_Operator_Overloading_and_Static]]。

> [!abstract] 一句话总结
> **复制（copy）** 为资源建立一个独立副本；**移动（move）** 在允许的条件下把资源的所有权交给另一个对象。`std::move` 本身不搬运资源，只是让一个表达式参与移动相关的重载决议。真正执行资源转移的是移动构造函数和移动赋值运算符。

## 目录

1. [课程结构与问题背景](#1-课程结构与问题背景)
2. [为什么复制昂贵：讲义中的 Photo](#2-为什么复制昂贵讲义中的-photo)
3. [资源所有权：One Treasure, One Owner](#3-资源所有权one-treasure-one-owner)
4. [Lvalue、Rvalue 与 `T&&`](#4-lvaluervalue-与-t)
5. [Copy Constructor 与 Move Constructor](#5-copy-constructor-与-move-constructor)
6. [Copy Assignment 与 Move Assignment](#6-copy-assignment-与-move-assignment)
7. [`std::move` 具体做什么](#7-stdmove-具体做什么)
8. [Rule of Zero 与 Rule of Five](#8-rule-of-zero-与-rule-of-five)
9. [课后实战：完整 MiniVector](#9-课后实战完整-minivector)
10. [错误复盘：从 Double Free 到 Move-and-Swap](#10-错误复盘从-double-free-到-move-and-swap)
11. [完整测试与扩展知识](#11-完整测试与扩展知识)
12. [自测与复习](#12-自测与复习)

---

# Part I — 原始 Slides 的知识主线

## 1. 课程结构与问题背景

**Slides 1–5**：讲义先复习上一讲的特殊成员函数（Special Member Functions），再宣布本节计划：

1. **Motivation: copying costs energy** —— 复制为什么昂贵；
2. **Move semantics** —— 通过资源转移避免不必要的复制；
3. **`std::move`** —— 如何显式把已有对象视为可移动来源；
4. **The Pirate Code: Rules of 0 and 5** —— 资源管理类的设计原则。

上一讲我们实现了：

```cpp
MiniVector(const MiniVector& other);            // Copy Constructor
MiniVector& operator=(const MiniVector& other); // Copy Assignment
~MiniVector();                                  // Destructor
```

这三个操作保证：

- **Copy Constructor**：新对象得到独立数组；
- **Copy Assignment**：已有对象在不泄漏内存的前提下得到独立副本；
- **Destructor**：释放本对象拥有的动态数组。

但现在引出了一个新问题：

**如果源对象马上就要销毁了，是否有必要申请一块新内存，把所有元素复制一遍，再把源对象的内存释放？**

这就是移动语义的动机。

## 2. 为什么复制昂贵：讲义中的 Photo

### 2.1 复制不是免费的

**Slides 6–7** 先从能耗讨论切入：在某些硬件实验条件下，内存数据访问的能源成本可能远高于整数加法。

讲义使用的示例数字是：

| 操作 | 讲义示例能耗 |
|---|---:|
| 两个 `int` 相加 | 约 `0.1 pJ` |
| 从内存读取一个 `int` | 约 `640 pJ` |

这组数字用于说明**减少不必要的数据搬运**可能很重要；它们并非所有现代 CPU、缓存层次和内存系统通用的测量值，不能机械地外推。

### 2.2 Photo 类

**Slides 8–11** 用一张图片作为案例：

```cpp
class Photo {
public:
    Photo(int width, int height);
    Photo(const Photo& other);
    Photo& operator=(const Photo& other);
    ~Photo();

private:
    int width;
    int height;
    int* data; // pixels
};
```

假设一张图片尺寸为 `1080 × 1080`，每个像素用一个 `int` 存储：

$$
1080\times 1080=1{,}166{,}400\text{ pixels}
$$

如果 `int` 为四字节，则像素存储本身约为 `4.45 MiB`（不计算对象元信息）。复制整张图片意味着申请新数组，并复制超过一百万个整数。

讲义中的析构函数：

```cpp
Photo::~Photo() {
    delete[] data;
}
```

说明 `Photo` 是资源的拥有者：**动态数组的释放责任由它承担。**

### 2.3 复制构造：两个独立的像素数组

**Slide 10** 对应的复制构造逻辑：

```cpp
Photo::Photo(const Photo& other)
    : width(other.width),
      height(other.height),
      data(new int[width * height]) {
    std::copy(other.data, other.data + width * height, data);
}
```

与我们上一讲的 `MiniVector` 深拷贝完全同构：

```cpp
MiniVector(const MiniVector& other)
    : size_(other.size_),
      data_(new int[other.size_]) {
    for (std::size_t i = 0; i < size_; ++i) {
        data_[i] = other.data_[i];
    }
}
```

复制完整数据量通常为 **$O(n)$**。这在两个对象都要继续使用时是合理的。

### 2.4 讲义中最关键的两个表达式

**Slide 12** 比较：

```cpp
Photo takePhoto();

Photo selfie = takePhoto();  // A

Photo retake(0, 0);
retake = takePhoto();        // B
```

**A：新对象初始化。**

在 C++17 中，`takePhoto()` 返回同类型的 prvalue，用它初始化 `selfie`，不需要先制造额外对象再复制/移动。这里可用 **Guaranteed Copy Elision（保证复制消除）** 来理解结果直接构造在目标位置。至于 `takePhoto` 内部如何返回局部具名对象，还可能涉及单独的 NRVO 规则。

**B：已经存在的对象被赋值。**

`retake` 早已存在。如果类只有 `operator=(const Photo&)`，那么 `takePhoto()` 的临时结果会被**深拷贝**到 `retake`；临时对象随后析构，它拥有的像素数组又被释放。

因此，**Slides 13–14** 提出：既然这个临时对象马上就会销毁，何不直接把它的像素数组交给 `retake`？

> [!tip] 对比
> - **Copy**：创建另一箱相同的宝藏。
> - **Move**：把原来的宝箱直接交出去，并撤销旧拥有者的所有权。

## 3. 资源所有权：One Treasure, One Owner

### 3.1 一个资源不能被两个独占拥有者同时释放

**Slide 11** 的核心原则：**One Treasure, One Owner**。

对于使用 `delete[] data` 的独占资源管理类，必须确保同一块数组不会由两个对象都在析构时释放。

错误示意：

```cpp
// 不能直接把这当作完整的移动操作：
this->data_ = other.data_;
// other.data_ 仍然保存同一地址
```

如果两个对象都执行 `delete[]`，就可能 **Double Free（重复释放）**，属于未定义行为。

### 3.2 移动的两个步骤

**Slides 16–17** 用图展示：

**Step 1 — Take the Pointer**

```cpp
data_ = other.data_;
```

目标对象接管原来的数组，**只复制指针值**，不复制整个像素数组。

**Step 2 — Leave the Old Owner Empty-Handed**

```cpp
other.data_ = nullptr;
```

源对象不再拥有该数组。因为 `delete[] nullptr` 合法，它之后仍可以安全析构。

从资源转移的角度看：

```text
移动前：
  a.data_ ────> [10, 20, 30]
  b：尚不存在

移动后：
  a.data_ == nullptr
  b.data_ ────> [10, 20, 30]
```

当然，**接管时必须照顾目标对象的原有资源**。如果目标已经存在，要先正确处理旧资源；如果目标还在构造，则没有旧资源可释放。这正是移动赋值与移动构造的区别。

### 3.3 为什么不能见到复制就直接改成移动？

**Slide 18**：

```cpp
void post(Photo whoAmI) {
    Photo selfie = whoAmI;
    whoAmI.getPixel(21, 24);
}
```

如果将 `whoAmI` 的资源转走，再继续把它当成原图访问，就可能出错。

讲义简化的原则是：**持久对象通常复制，临时对象更适合移动。** 但要注意这是教学直觉；严格来说，值类别、类型提供的重载和开发者的明确意图才决定具体行为，具名对象也可以通过 `std::move` 成为移动来源。

## 4. Lvalue、Rvalue 与 `T&&`

**Slide 19** 介绍通过参数重载区分左值与右值。

### 4.1 值类别是表达式的性质

```cpp
int x = 10;
int y = x + 2;
```

- `x` 是 **lvalue（左值）表达式**，指代有身份的对象。
- `x + 2` 是 **prvalue（纯右值）表达式**。
- `std::move(x)` 是 **xvalue（将亡值）表达式**。

C++ 的分类可以概括为：

```text
表达式
├── glvalue
│   ├── lvalue
│   └── xvalue  ──────┐
└── prvalue ─────────┤
                     └── rvalue = prvalue + xvalue
```

**不要将“在等号右边”与“是右值”混为一谈。** 例如 `int y = x;` 右边的 `x` 仍是左值。

### 4.2 三种常见引用形式

| 参数类型 | 典型绑定对象 | 作用 |
|---|---|---|
| `T&` | 非 const 左值 | 可修改已有对象 |
| `const T&` | 左值或右值 | 只读访问，常用于复制构造 |
| `T&&` | 右值表达式 | 可成为移动构造/移动赋值的来源 |

例如：

```cpp
void inspect(const MiniVector&) {
    std::cout << "const lvalue reference\n";
}

void inspect(MiniVector&&) {
    std::cout << "rvalue reference\n";
}

MiniVector a(3);
inspect(a);              // const lvalue reference
inspect(MiniVector(3));  // rvalue reference
inspect(std::move(a));   // rvalue reference
```

`const T&` 也能绑定右值，但当 `T&&` 同时可用时，右值通常优先匹配后者。

### 4.3 具名右值引用变量仍是左值表达式

这是我们实战里遇到的**关键陷阱**：

```cpp
void f(MiniVector&& other) {
    MiniVector copy = other;             // other 是具名左值表达式：调用复制构造
    MiniVector moved = std::move(other); // xvalue：可匹配移动构造
}
```

**“变量的类型为 `T&&`”不等于“使用这个变量时表达式仍是右值”。**

同样，`swap(other)` 中具名的 `other` 是左值，因此它会匹配 `swap(MiniVector&)`，而不是你可能另外声明的 `swap(MiniVector&&)`。

## 5. Copy Constructor 与 Move Constructor

**Slide 22** 把它们并排对照。

### 5.1 Copy Constructor

```cpp
Photo::Photo(const Photo& other)
    : width(other.width),
      height(other.height),
      data(new int[width * height]) {
    std::copy(other.data, other.data + width * height, data);
}
```

关键特征：

- **新建数组**；
- **复制所有像素**；
- 两个对象成为各自资源的拥有者；
- 对这个 `Photo` 的数组复制，复杂度约 `O(n)`。

### 5.2 Move Constructor

```cpp
Photo::Photo(Photo&& other)
    : width(other.width),
      height(other.height),
      data(other.data) {
    other.data = nullptr;
}
```

关键特征：

- **不新建像素数组**；
- **不复制每个像素**；
- 接管指针；
- 清空源对象的所有权指针；
- 对这个 `Photo`，复杂度约 `O(1)`。

> [!important] 移动构造时不要 `delete[] data_`
> Move Constructor 正在构造一个新对象：若 `data_` 尚未初始化，先 `delete[] data_` 是未定义行为。应当使用**成员初始化列表直接接管源指针**，例如 `data_(other.data_)`，然后清空源指针。

### 5.3 我们使用的 `std::exchange` 版本

上一轮实践中，你把 `MiniVector` 的 Move Constructor 写成：

```cpp
MiniVector(MiniVector&& other) noexcept
    : size_(std::exchange(other.size_, 0)),
      data_(std::exchange(other.data_, nullptr)) {}
```

`std::exchange(obj, new_value)`：**返回旧值，同时将对象设置为新值**。因此这段代码既接管源对象的资源，又让源对象进入一个定义明确的空状态。

对当前 `MiniVector<int>` 而言，只交换标量与指针，移动构造本身不分配内存、通常为 `O(1)`。

## 6. Copy Assignment 与 Move Assignment

**Slide 23** 并排展示了复制赋值和移动赋值。

### 6.1 复制赋值：目标对象需要独立副本

讲义演示的基本步骤是：释放旧数组、更新尺寸、申请新数组、逐元素复制。

> [!warning] 关于讲义代码的异常安全
> Slide 23 的复制赋值示例为说明复制成本而简化了流程：**先 `delete[]` 再 `new[]`**。如果分配抛出异常，原对象可能处于不一致状态。我们在 Lecture 12 使用的 **Copy-and-Swap** 能提供更好的异常安全保证，实际练习优先采用它。

### 6.2 移动赋值：目标对象已经存在

讲义中的 Move Assignment 核心示例：

```cpp
Photo& Photo::operator=(Photo&& other) {
    if (this == &other) return *this;

    delete[] data;       // 处理目标原来的资源
    width = other.width;
    height = other.height;
    data = other.data;   // 接管源指针
    other.data = nullptr;

    return *this;
}
```

不同于 Move Constructor，Move Assignment 的目标对象**原本就可能拥有资源**，因此必须考虑旧资源的正确释放。

| 比较 | Move Constructor | Move Assignment |
|---|---|---|
| 目标对象 | 正在创建 | 已经存在 |
| 是否有旧数组要处理 | 没有 | 可能有 |
| 来源 | `T&&` | `T&&` |
| 核心行为 | 接管资源并清空源对象 | 处理旧资源、接管资源、清空源对象 |

> [!note] `noexcept` 不是“编译器自动优化移动”的魔法
> 对于只操作指针和整数的移动函数，可以合理声明 `noexcept`。它也是 `std::vector` 等容器在重新安置元素时考虑使用移动操作的重要属性之一。某些类型的移动可能抛异常，不能无条件都加 `noexcept`。

## 7. `std::move` 具体做什么？

**Slides 25–27** 是本讲的另一核心。

### 7.1 不会自动“偷走”一个具名左值

```cpp
MiniVector a(100);
MiniVector b = a;             // Copy Constructor
MiniVector c = std::move(a);  // Move Constructor（如果有匹配的移动构造）
```

`a` 是有名字的左值表达式。C++ 不会仅仅因为我们未来不打算使用它就自动转移它的资源。

### 7.2 `std::move` 本身不移动任何数据

**Slide 27 标题：`std::move Doesn't Move Anything!`**

`std::move` 的本质可近似理解为一个保留 const 性质的类型转换：

```cpp
static_cast<T&&>(object)
```

准确的模板实现还涉及类型推导与去引用；重要的是：**得到一个 xvalue 表达式**，使相应的移动构造/移动赋值成为重载候选。

真正处理指针、数组和所有权的是特殊成员函数：

```cpp
MiniVector(MiniVector&& other);            // 实际接管资源
MiniVector& operator=(MiniVector&& other); // 实际处理已有资源并接管
```

### 7.3 `std::move` 不保证发生移动

如果一个类**只有**复制构造：

```cpp
MiniVector(const MiniVector&);
```

而没有可用的移动构造，那么：

```cpp
MiniVector b = std::move(a);
```

仍可能调用复制构造。原因是 xvalue 可以绑定到 `const MiniVector&`。

因此不应该把 `std::move(a)` 误读成“资源肯定已经移动”。

### 7.4 `const` 对象的特殊情况

```cpp
const MiniVector a(100);
MiniVector b = std::move(a);
```

`std::move(a)` 产生的表达式是 `const MiniVector&&`，并不会去掉 `const`。

常见移动构造签名 `MiniVector(MiniVector&&)` 不能绑定这个 `const` 右值，故若复制构造可用，通常仍然执行复制。

### 7.5 移动后能否再使用源对象？

讲义给了一个方便初学者记忆的保守建议：移动后不要再把源对象当成原来的值使用。

**更准确的 C++ 规则**：

- 被移动的对象必须保持**有效、可安全析构**的状态；
- 它的具体内容取决于该类型的移动操作；
- 对标准库中常见的可移动类型，移动后往往处于“有效但值未指定”的状态；
- 对我们自己的 `MiniVector`，明确设置了 `data_ == nullptr`、`size_ == 0`，所以可以安全查询 `size()` 或重新赋值；
- 不能未经确认就执行 `a[0]` 等需要有效元素的操作。

```cpp
MiniVector a(3);
MiniVector b = std::move(a);

assert(a.size() == 0); // 针对我们自己的 MiniVector，合法
// a[0] = 1;            // 不合法：此时为空，越界访问
```

### 7.6 讲义的相册示例

**Slide 26** 用 `std::vector<Photo>` 的插入操作说明为何需要对元素进行移动：

```cpp
// 讲义展示的算法意图：向后移动相册元素
album[i] = std::move(album[i - 1]);
```

如果可调用移动赋值，则可能避免对每一张照片复制全部像素。这里的循环属于教学示意，并不是完整健壮的 `std::vector` 插入实现。实际开发时应优先使用 `std::vector::insert` 等标准接口。

## 8. Rule of Zero 与 Rule of Five

**Slides 28–30** 用海盗规则总结。

### 8.1 Rule of Zero

如果一个类不直接拥有需要手动管理的资源，就尽量不自行声明以下特殊成员函数：

```cpp
~T();
T(const T&);
T& operator=(const T&);
T(T&&);
T& operator=(T&&);
```

例如：

```cpp
class StudentRecord {
private:
    std::string name_;
    std::vector<int> scores_;
};
```

这里让 `std::string`、`std::vector` 各自负责正确的复制、移动、释放即可。**Rule of Zero 是首选。**

### 8.2 Rule of Five

如果类需要自己拥有资源，且你已显式实现复制和销毁，通常也应该一起考虑两个移动操作：

| 特殊成员函数 | 目的 |
|---|---|
| `~T()` | 释放所拥有资源 |
| `T(const T&)` | 深拷贝，建立新资源 |
| `T& operator=(const T&)` | 对已有对象深拷贝赋值 |
| `T(T&&)` | 构造时转移资源 |
| `T& operator=(T&&)` | 赋值时转移资源 |

这是 Rule of Five；它是**设计指导原则**，不是让所有类机械实现五个函数的强制语言规定。

### 8.3 为什么“有自定义析构”很重要？

声明自定义析构或复制特殊成员函数会影响移动特殊成员函数的隐式生成。你在 Lecture 12 写过自定义 Copy Constructor、Copy Assignment、Destructor 的 `MiniVector`，因此不能假设编译器还会自动为你创建合适的 Move Constructor / Move Assignment。

讲义第 30 页的最终总结：

- 复制数据耗费时间和能量；
- 一个独占资源应有清晰的所有者；
- `&&` 可帮助通过重载区分某些右值来源；
- `std::move` 只是转换表达式；
- 能用 Rule of Zero 就用，必须自管资源时认真考虑 Rule of Five。

---

# Part II — 我们的 MiniVector 实战（讲义之外的延伸）

## 9. 课后实战：完整 MiniVector

这是你在 Lecture 12 和 Lecture 13 逐步实现的最终版本。保留了你选择的 **Copy-and-Swap** 与 **Move-and-Swap** 两种资源复用设计，并加入完整 C++17 所需的头文件。

```cpp
#pragma once

#include <cstddef>
#include <utility>

class MiniVector {
private:
    std::size_t size_;
    int* data_;

public:
    // 普通构造：申请数组并零初始化
    explicit MiniVector(std::size_t n)
        : size_(n), data_(new int[n]{}) {}

    // 1. Copy Constructor：深拷贝
    MiniVector(const MiniVector& other)
        : size_(other.size_),
          data_(new int[other.size_]) {
        for (std::size_t i = 0; i < size_; ++i) {
            data_[i] = other.data_[i];
        }
    }

    // 2. Destructor：释放资源
    ~MiniVector() {
        delete[] data_;
    }

    // 辅助函数：只交换元数据与指针，不复制数组
    void swap(MiniVector& other) noexcept {
        using std::swap;
        swap(size_, other.size_);
        swap(data_, other.data_);
    }

    // 3. Copy Assignment：Copy-and-Swap
    MiniVector& operator=(const MiniVector& other) {
        if (this == &other) return *this;
        MiniVector tmp = other;  // 深拷贝：可能分配内存
        swap(tmp);               // 不抛异常地提交新状态
        return *this;           // tmp 释放自己现在持有的旧数组
    }

    // 4. Move Constructor：取走资源并清空源对象
    MiniVector(MiniVector&& other) noexcept
        : size_(std::exchange(other.size_, 0)),
          data_(std::exchange(other.data_, nullptr)) {}

    // 5. Move Assignment：Move-and-Swap
    MiniVector& operator=(MiniVector&& other) noexcept {
        MiniVector tmp(std::move(other)); // 接管源资源，源对象变空
        swap(tmp);                        // 当前对象获得新资源
        return *this;                     // tmp 析构并释放旧数组
    }

    int& operator[](std::size_t index) { return data_[index]; }
    const int& operator[](std::size_t index) const { return data_[index]; }

    std::size_t size() const { return size_; }
};
```

### 9.1 为什么这是完整的 Rule of Five？

| 函数 | 核心实现 | 当前教学类的复杂度 |
|---|---|---|
| Copy Constructor | `new[]` + 逐元素复制 | `O(n)` |
| Copy Assignment | 复制临时对象 + `swap` | `O(n)` |
| Move Constructor | `std::exchange` 转移指针与长度 | `O(1)` |
| Move Assignment | 移动临时对象 + `swap` | `O(1)` |
| Destructor | `delete[]` 释放数组 | 释放调用的成本与实现/分配器有关 |

> [!warning] 这是教学用的动态数组类
> - `operator[]` 没有边界检查；移动后 `size_ == 0` 时不能访问 `a[0]`。
> - 没有实现容量、扩容、迭代器等真实 `std::vector` 接口。
> - 当数组元素类型推广到可能抛异常的 `T` 时，需要重新检查 Copy Constructor 的异常安全。
> - **真实项目优先考虑 `std::vector<int>`，遵循 Rule of Zero。**

### 9.2 Copy-and-Swap 过程（复习 Lecture 12）

```cpp
MiniVector& operator=(const MiniVector& other) {
    if (this == &other) return *this;
    MiniVector tmp = other; // 深拷贝，tmp 有自己的新数组
    swap(tmp);              // tmp 接手当前对象的旧数组
    return *this;           // tmp 自动析构并释放旧数组
}
```

```text
初始：   a -> A（旧数组）    b -> B（源数组）
复制：   a -> A             b -> B    tmp -> B'（独立副本）
交换：   a -> B'            b -> B    tmp -> A
结束：   tmp 析构释放 A      a 保留 B'
```

如果复制临时对象抛出 `std::bad_alloc`，`swap` 没执行，`a` 仍拥有旧数组；因此对 `int` 数组可提供强异常保证。

### 9.3 Move-and-Swap 过程（Lecture 13 练习最终成果）

```cpp
MiniVector& operator=(MiniVector&& other) noexcept {
    MiniVector tmp(std::move(other));
    swap(tmp);
    return *this;
}
```

```text
初始：       a -> A（旧数组）       b -> B（源数组）
构造 tmp：   a -> A                b -> nullptr    tmp -> B
交换：       a -> B                b -> nullptr    tmp -> A
结束：       tmp 析构释放 A         a 保留 B，b 为空
```

这里没有显式写 `delete[]`，因为**临时对象的析构函数负责释放被替换掉的旧资源**。

> [!important] RAII 的真正价值
> 不是把 `delete[]` 藏起来，而是让每个资源在任何时刻都有正确的拥有者。通过构造、`swap` 和析构的组合，复杂操作可以重用已经验证正确的行为。

## 10. 错误复盘：从 Double Free 到 Move-and-Swap

本节记录**你在真实编程过程中遇到的四次关键问题**。

### 10.1 错误一：在 Move Constructor 中先 `delete[] data_`

最初写法：

```cpp
MiniVector(MiniVector&& other) {
    delete[] data_; // 错误！目标对象尚未初始化 data_
    data_ = other.data_;
    size_ = other.size_;
    other.data_ = nullptr;
    other.size_ = 0;
}
```

**原因**：构造新对象时，`data_` 如果没有初始化，其值不确定，不能释放。这里混淆了“构造”与“对已有对象赋值”。

**修正**：使用初始化列表直接建立新对象状态：

```cpp
MiniVector(MiniVector&& other) noexcept
    : size_(std::exchange(other.size_, 0)),
      data_(std::exchange(other.data_, nullptr)) {}
```

### 10.2 错误二：额外重载 `swap(MiniVector&&)`，并清空它

曾尝试：

```cpp
void swap(MiniVector&& other) noexcept {
    using std::swap;
    swap(size_, other.size_);
    swap(data_, other.data_);
    other.data_ = nullptr;
    other.size_ = 0;
}
```

如果两个对象原本都拥有数组，交换后 `other` 获得了当前对象的旧数组，但马上置空其指针，可能**泄漏旧数组**。

`swap` 应该只交换两个对象的状态，不应擅自“丢弃”某一方的资源。

**最终决定**：删除这个重载，只保留：

```cpp
void swap(MiniVector& other) noexcept {
    using std::swap;
    swap(size_, other.size_);
    swap(data_, other.data_);
}
```

### 10.3 错误三：移动赋值中先释放旧资源，再把失效指针交换给源对象

曾写：

```cpp
MiniVector& operator=(MiniVector&& other) noexcept {
    if (this == &other) return *this;
    delete[] data_;
    swap(other);  // 把失效的旧 data_ 交换到 other
    return *this;
}
```

这里 `swap(other)` 选择的是 `swap(MiniVector&)`：因为**具名变量 `other` 是左值表达式**，即使参数类型为 `MiniVector&&`。

更严重的是，源对象最终可能持有已经释放的旧指针，析构时引发 **Double Free**。

### 10.4 错误四：在上一版基础上手动清空源对象

进一步尝试：

```cpp
MiniVector& operator=(MiniVector&& other) noexcept {
    if (this == &other) return *this;
    delete[] data_;
    swap(other);
    other.data_ = nullptr;
    other.size_ = 0;
    return *this;
}
```

这通常能避免上一版的重复释放，但仍然将已经释放的旧指针值暂时传递给其他对象，且操作职责混乱。**不值得依赖这种实现方式。**

正确的设计要么：

- 释放旧数组后，直接 `std::exchange(other.data_, nullptr)` 接管新指针；
- 要么采用你最终选择的 **Move-and-Swap**，让临时对象负责旧资源销毁。

### 10.5 最终版本的优点

```cpp
MiniVector& operator=(MiniVector&& other) noexcept {
    MiniVector tmp(std::move(other));
    swap(tmp);
    return *this;
}
```

- 资源只转移，不复制数组；
- 避免手动释放旧资源；
- `tmp` 析构负责旧数组；
- 语义清楚，适合当前类的 `noexcept` 承诺；
- 对当前实现的**自我移动赋值**也安全。

### 10.6 为什么本实现无需显式检查自我移动赋值？

```cpp
MiniVector a(3);
a = std::move(a);
```

过程：

1. 从 `a` 移动构造 `tmp`，`a` 暂时为空，`tmp` 接管原数组；
2. `a.swap(tmp)`，数组又回到 `a`；
3. `tmp` 为空，安全析构。

因此**这个特定实现**会保留 `a` 原有的数据。

> [!caution] 不要推广成普遍规则
> 其他类的自我移动赋值不一定保留原值。是否能安全处理自我移动、移动后状态如何，都取决于具体类型的契约和实现。

## 11. 完整测试与扩展知识

### 11.1 可独立运行的测试程序

把上面 `MiniVector` 定义放入 `MiniVector.h`，保存以下程序为 `test_move.cpp`：

```cpp
#include "MiniVector.h"

#include <cassert>
#include <iostream>
#include <type_traits>
#include <utility>

int main() {
    static_assert(std::is_copy_constructible_v<MiniVector>);
    static_assert(std::is_copy_assignable_v<MiniVector>);
    static_assert(std::is_move_constructible_v<MiniVector>);
    static_assert(std::is_move_assignable_v<MiniVector>);
    static_assert(std::is_nothrow_move_constructible_v<MiniVector>);
    static_assert(std::is_nothrow_move_assignable_v<MiniVector>);

    MiniVector a(3);
    a[0] = 10;
    a[1] = 20;
    a[2] = 30;

    // Copy Constructor：新数组，应当与 a 的底层地址不同
    MiniVector copied = a;
    assert(copied.size() == 3);
    assert(copied[0] == 10);
    assert(&copied[0] != &a[0]);
    copied[0] = 99;
    assert(a[0] == 10);

    // Move Constructor：接管 a 原数组，底层地址不变
    int* original = &a[0];
    MiniVector moved = std::move(a);
    assert(a.size() == 0);
    assert(moved.size() == 3);
    assert(&moved[0] == original);
    assert(moved[1] == 20);

    // Copy Assignment：独立数组
    MiniVector x(2);
    x = moved;
    assert(x.size() == 3);
    assert(&x[0] != &moved[0]);
    assert(x[2] == 30);

    // Move Assignment：保持底层地址不变
    MiniVector y(7);
    y = std::move(moved);
    assert(moved.size() == 0);
    assert(y.size() == 3);
    assert(&y[0] == original);

    // Self Move Assignment：借助引用显式验证此实现的行为
    // （直接写 y = std::move(y) 在部分编译器上会触发 self-move 警告）
    MiniVector& same_object = y;
    y = std::move(same_object);
    assert(y.size() == 3);
    assert(&y[0] == original);
    assert(y[0] == 10);

    // 空数组和复制/移动后的空状态
    MiniVector empty(0);
    MiniVector copy_empty = empty;
    MiniVector move_empty = std::move(copy_empty);
    assert(empty.size() == 0);
    assert(copy_empty.size() == 0);
    assert(move_empty.size() == 0);

    std::cout << "All Rule-of-Five tests passed!\n";
}
```

编译示例（Linux/macOS，Clang/GCC）：

```bash
c++ -std=c++17 -Wall -Wextra -Wpedantic -Werror \
    -fsanitize=address,undefined -fno-omit-frame-pointer -g \
    test_move.cpp -o test_move
./test_move
```

> [!note] 有关 Sanitizer
> AddressSanitizer 可以检测很多 `use-after-free`、重复释放和越界访问问题；UndefinedBehaviorSanitizer 可以检测部分未定义行为。**测试通过不等于形式化证明完全无错误**，但对于这一类手动管理指针的练习非常值得使用。

### 11.2 为什么 `noexcept` 对标准容器有意义？（补充）

对于一个支持复制和移动的类型，`std::vector<T>` 扩容时需要把已有元素迁移到新存储区域。为了维护异常安全保证，标准库实现可能在移动可能抛异常且可复制时选择复制；如果移动构造是 `noexcept`，更容易使用移动。

可以检查：

```cpp
static_assert(std::is_nothrow_move_constructible_v<MiniVector>);
```

但不要误以为 `noexcept` 改变了移动构造函数内部的算法；它只是承诺没有异常从该函数传播出去。

### 11.3 `std::move` 与 `std::exchange` 的区别（补充）

| API | 作用 | 是否修改传入对象 |
|---|---|---|
| `std::move(x)` | 将表达式转换为 xvalue | **自身不修改** `x` |
| `std::exchange(x, v)` | 将 `x` 设置为 `v` 并返回旧值 | **会修改** `x` |
| `std::swap(x, y)` | 交换两个对象的值或状态 | **会修改** 两者 |

因此：

```cpp
int x = 42;
auto&& ref = std::move(x);  // x 仍是 42；仅转换表达式
int old = std::exchange(x, 0); // old == 42，x == 0
```

### 11.4 对 `const` 使用 std::move 不一定有效（补充）

```cpp
const MiniVector a(100);
MiniVector b = std::move(a);
```

这里不能通过普通 `MiniVector(MiniVector&&)` 转移源对象的资源；如果复制构造可用，通常会调用 `MiniVector(const MiniVector&)`。

### 11.5 不要随便对即将返回的局部变量写 std::move（补充）

以下写法常常是更合适的：

```cpp
MiniVector build() {
    MiniVector value(100);
    return value; // 允许 NRVO；若未消除，可能走隐式移动
}
```

强行改成：

```cpp
return std::move(value);
```

可能妨碍 NRVO。**不要把 `std::move` 理解为“加上就更快”的性能魔法。**

---

# Part III — 自测、重做任务与复习

## 12. 自测与复习

### 12.1 核心自测题（建议先口头作答）

1. `Photo selfie = takePhoto()` 和 `retake = takePhoto()` 为什么在只有复制操作时成本不同？
2. Move Constructor 与 Copy Constructor 在资源所有权上有什么根本区别？
3. `T&& other` 的 `other` 为什么在函数体内仍是左值表达式？
4. `std::move(a)` 是否保证一定调用 Move Constructor？为什么？
5. 为什么移动后需要防止源对象再释放已交出的数组？
6. Move Assignment 相比 Move Constructor 多了哪一个资源管理责任？
7. 为什么 `std::move(const_object)` 常常仍然调用复制构造？
8. 为什么我们的 `MiniVector` Move Constructor 使用 `std::exchange`？
9. 为什么 Move-and-Swap 不需要显式写 `delete[]`？
10. 如果将 `data_` 改成 `std::vector<int>`，还需要手写 Rule of Five 吗？

<details>
<summary>展开参考答案</summary>

1. 同类型 prvalue 初始化新对象在 C++17 中直接构造结果对象，不要求额外复制/移动；给已有对象赋值则需要调用赋值操作。若只有复制赋值，临时结果的数据将被深拷贝，随后临时对象销毁。
2. 复制建立资源的独立副本；移动可以让新对象接管资源，并让源对象失去该资源所有权。
3. 因为具名变量表达式是左值；引用类型本身不改变具名表达式的值类别。
4. 不保证。`std::move` 只转换值类别；没有可用移动操作时可能仍然复制。
5. 防止两个拥有者对同一块内存执行 `delete[]`，产生 Double Free。
6. 目标对象已经存在，可能持有旧资源，必须正确释放或转交旧资源。
7. `std::move` 保留 `const`；结果通常是 `const T&&`，不能绑定需要修改源对象的常规 `T&&` 移动构造。
8. 它一次完成“取走原值”和“把源对象重置为空”，语义清晰。
9. 临时对象通过移动接管新资源，交换后临时对象持有目标的旧资源，函数结束由临时对象的析构函数自动释放。
10. 多数情况下不需要。让 `std::vector` 管理数组，遵循 Rule of Zero。

</details>

### 12.2 再次独立完成 MiniVector 的训练任务

- [x] 实现深拷贝 `MiniVector(const MiniVector&)`。
- [x] 实现正确的 `delete[]` 析构函数。
- [x] 实现 Copy-and-Swap 复制赋值。
- [x] 实现 `swap(MiniVector&) noexcept`。
- [x] 实现使用 `std::exchange` 的 Move Constructor。
- [x] 避免 `swap(MiniVector&&)` 错误设计。
- [x] 实现 Move-and-Swap 移动赋值。
- [x] 理解具名右值引用表达式依然是左值。
- [x] 理解并验证自我移动赋值在本实现中的行为。
- [ ] **下次不看笔记**，独立重写五个特殊成员函数与 `swap`。
- [ ] 额外尝试将底层数组换成 `std::vector<int>`，对比 Rule of Zero 的简洁程度。

### 12.3 课程最后的知识卡片

| 术语 | 一句话解释 |
|---|---|
| **Deep Copy** | 创建资源独立副本 |
| **Move Semantics** | 将资源所有权转移给目标对象 |
| **Lvalue** | 有身份的左值表达式 |
| **Rvalue** | 包含 prvalue 与 xvalue 的值类别 |
| **Rvalue Reference** | `T&&`，让 API 区分特定右值来源 |
| **`std::move`** | 转成 xvalue，不直接移动资源 |
| **`std::exchange`** | 返回旧值并设置新值 |
| **Move Constructor** | 新对象接管已有资源 |
| **Move Assignment** | 已有对象处理旧资源并接管新资源 |
| **`noexcept`** | 声明异常不会传播出函数 |
| **RAII** | 资源生命周期绑定拥有者对象 |
| **Rule of Zero** | 优先让资源管理成员自动处理特殊成员函数 |
| **Rule of Five** | 手动管理资源时统一考虑析构、复制与移动的五项操作 |

> [!success] Lecture 13 完成
> 从 Lecture 12 的 Deep Copy 和 Copy-and-Swap，发展到本讲的 Move Constructor 与 Move-and-Swap，你已经把“**独占动态资源的生命周期**”串成了完整的实践链条。
>
> **最值得记住的三句话：**
> 1. `std::move` itself doesn't move anything.
> 2. A named `T&&` parameter is an lvalue expression.
> 3. Move transfers ownership; correct RAII ensures one resource is freed exactly once.
