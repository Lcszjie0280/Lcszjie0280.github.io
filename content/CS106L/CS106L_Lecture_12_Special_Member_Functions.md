---
title: "CS106L Lecture 12 — Special Member Functions"
aliases:
  - "CS106L L12 特殊成员函数"
course: Stanford CS106L
lecture: 12
year: 2026
language: C++17
tags:
  - study/cpp
  - course/CS106L
  - cpp/special-member-functions
  - cpp/RAII
  - cpp/copy-and-swap
status: completed
---

# CS106L Lecture 12 — Special Member Functions

> [!info] 课程与资料
> **Stanford CS106L · Fall 2026 · Lecture 12 学习笔记**  
> 原始 Slides：[2026Fall-12-SpecialMemberFunctions.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-12-SpecialMemberFunctions.pdf)（50 页）  
> **编号备注：** PDF 文件名是 `Lecture 12`，但 PDF 封面文字为 *Lecture 13: Special Member Functions*。本笔记依照所给文件**实际内容**整理，仍沿用学习进度中的 Lecture 12 命名。  
> **范围说明：** Slides 最后仅以复制开销引出 Move Semantics；右值引用、`std::move`、移动构造与移动赋值的实现留给 Lecture 13，不在本讲展开。

> [!success] 本讲完成情况
> 已独立完成 `MiniVector` 的深拷贝、析构、复制赋值、Copy-and-Swap；完成 `StudentRecord` 的 `= default` 和 `PasswordVault` 的 `= delete` 练习。以下保留**课堂原有主线**与**亲手写代码的错误—修复过程**，并明确标出课外延伸。

## 目录 / 学习路线

1. [[#1 从上一讲衔接到特殊成员函数|六大特殊成员函数]]
2. [[#2 Constructor 与 Member Initializer List|成员初始化列表]]
3. [[#3 默认复制与 Shallow Copy 陷阱|浅拷贝问题]]
4. [[#4 Deep Copy 与 Copy Constructor|深拷贝]]
5. [[#5 Copy Assignment 与异常安全（实践扩展）|复制赋值与异常安全]]
6. [[#6 Copy-and-Swap（实践扩展）|Copy-and-Swap]]
7. [[#7 = delete 与 = default|默认/删除函数]]
8. [[#8 Rule of Zero 与 Rule of Three|设计原则]]
9. [[#9 可编译的完整参考实现和测试|代码归档]]
10. [[#10 真实错误复盘|错误复盘]]
11. [[#11 自测题与答案|自测]]

---

# 1. 从上一讲衔接到特殊成员函数

**Slides 对应：PDF 第 6–18 页附近。**

Lecture 11 中，我们为 `Hero` 实现过 `operator<`、非成员 `operator+`、`operator<<` 和 `static` 对象计数器；还区分了复制构造与复制赋值。Lecture 12 关注更底层的问题：**当对象持有一块资源时，C++ 该如何创建、复制、赋值与销毁这个对象？**

## 1.1 The Special 6

| 名称 | 典型声明 | 主要职责 |
|---|---|---|
| Default constructor | `T()` | 不提供实参创建对象 |
| Destructor | `~T()` | 生命周期结束时清理资源 |
| Copy constructor | `T(const T&)` | 用已有对象初始化**新**对象 |
| Copy assignment | `T& operator=(const T&)` | 用已有对象**赋值给已存在**的对象 |
| Move constructor | `T(T&&)` | 移动构造；本讲只认识其名字 |
| Move assignment | `T& operator=(T&&)` | 移动赋值；留待 Lecture 13 |

> [!warning] 生成规则不是“永远自动生成六个”
> Slides 为教学简化了描述。准确地说：编译器是否**隐式声明**、定义或删除某个特殊成员函数，取决于该类已声明哪些函数、有哪些成员以及语言版本。例如：
> - 写了一个带参数的构造函数后，编译器不再隐式声明默认构造函数。
> - 显式声明复制构造、复制赋值或析构函数会影响隐式移动操作的生成。
> - 由于成员不可复制，隐式复制函数可能被定义为 `deleted`。
> - `= default` 也**不保证**生成的函数一定可用。

## 1.2 识别调用：Copy Constructor vs Copy Assignment

```cpp
Widget first;
Widget second = first;   // Copy Constructor：second 是新对象
Widget third(first);     // Copy Constructor：third 是新对象

Widget fourth;
fourth = first;          // Copy Assignment：fourth 已经存在
```

> [!tip] 判断规则
> **关键不是有没有 `=`，而是左侧对象在表达式之前是否已经存在。**
>
> `T b = a;` 是 **copy-initialization**，不是把一个已构造好的 `b` 赋值。

**析构时机：** 自动存储期的对象在其作用域结束时调用析构函数；动态分配的对象在被正确 `delete` 时析构。并非所有对象都“只有离开作用域才析构”。

---

# 2. Constructor 与 Member Initializer List

**Slides 对应：PDF 第 20–28 页附近。**

## 2.1 在构造函数体内赋值 vs 直接初始化

讲义从模板 `Vector<T>` 出发：

```cpp
// 构造函数体内赋值（示意）
template <typename T>
Vector<T>::Vector() {
    _size = 0;
    _capacity = 4;
    _data = new T[_capacity];
}
```

更合适的写法：

```cpp
template <typename T>
Vector<T>::Vector()
    : _size(0), _capacity(4), _data(new T[_capacity]) {}
```

区别在于：**成员初始化列表直接构造成员**；函数体中的 `=` 则是在成员已经初始化之后进行赋值。对于类成员，这可能避免一次默认构造后再赋值的额外操作。对于未初始化的基本类型成员，要注意它们可能处于**不确定值**状态，而不是自动置零。

## 2.2 `const` 与引用成员

```cpp
class MyClass {
    const int constant_;
    int& reference_;
public:
    MyClass(int value, int& ref)
        : constant_(value), reference_(ref) {}
};
```

- `const` 成员在构造时必须获得初始值，不能等进入函数体后再赋值。
- 引用成员必须在初始化时绑定对象，之后也不能改为绑定另一个对象。
- 若成员类型没有默认构造函数，通常同样需要在初始化列表中构造它。

> [!important] 附加规则：成员实际初始化顺序
> 成员初始化的**实际顺序是它们在类中声明的顺序**，不是初始化列表写出的顺序。
>
> ```cpp
> class Demo {
>     int a_;
>     int b_;
> public:
>     Demo() : b_(10), a_(5) {}  // 先初始化 a_，再初始化 b_
> };
> ```
>
> 因此依赖前一个成员的初始化时，应保证声明顺序正确。

---

# 3. 默认复制与 Shallow Copy 陷阱

**Slides 对应：PDF 第 29–33 页。**

## 3.1 Member-wise Copying（逐成员复制）

对于普通成员，默认复制构造函数会对各个成员执行相应的复制构造。考虑：

```cpp
class Student {
    std::string name_;
    int age_;
};
```

复制 `Student` 时：
- `int` 按值复制；
- `std::string` 调用其自身的复制机制，维护独立的字符串值。

这并不是编译器无脑 `memcpy` 整个对象，而是**依据成员类型调用正确的复制操作**。

## 3.2 裸指针为何出问题

```cpp
class MiniVector {
    std::size_t size_;
    int* data_;
};
```

编译器默认复制会复制 `data_` 这个**地址值**，不会自动复制地址背后的数组：

```text
原对象 a                         新对象 b
+----------+                     +----------+
| size_=3  |                     | size_=3  |
| data_ ---+---------+-----------+--- data_ |
+----------+         |           +----------+
                     v
               [ 10, 20, 30 ]    同一块动态数组！
```

可能带来两种不同后果：
1. **别名问题（aliasing）**：修改 `b[0]`，`a[0]` 也随之改变；
2. **双重释放（double delete）**：如果两个对象析构时都执行 `delete[] data_`，第二次释放会触发未定义行为。

**Shallow Copy（浅拷贝）** 的问题不是“所有指针一复制就错”，而是：**当裸指针代表独占所有权时，默认复制地址违背了类想要实现的值语义和所有权语义。**

---

# 4. Deep Copy 与 Copy Constructor

**Slides 对应：PDF 第 33–34 页。**

## 4.1 Deep Copy（深拷贝）的目标

新对象应当拥有**不同的底层数组**，但元素值相等：

```text
MiniVector a               MiniVector b
+----------+               +----------+
| size_=3  |               | size_=3  |
| data_ ---+---> [10,20,30]| data_ ---+---> [10,20,30]
+----------+     heap A    +----------+     heap B

heap A 与 heap B 是两块不同内存。
```

## 4.2 你的 Copy Constructor（经规范化排版）

```cpp
MiniVector(const MiniVector& other)
    : size_(other.size_),
      data_(new int[other.size_]) {
    for (std::size_t i = 0; i < size_; ++i) {
        data_[i] = other.data_[i];
    }
}
```

操作顺序：
1. 从 `other` 初始化 `size_`；
2. `new int[...]` 申请一块**新数组**；
3. 逐元素复制数值。

构造函数：

```cpp
explicit MiniVector(std::size_t n)
    : size_(n), data_(new int[n]{}) {}
```

这里 `new int[n]{}` 对整数数组做值初始化（元素为 0）；而复制构造中的 `new int[n]` 不会先清零，但它随即填写每个元素，符合此例需求。

## 4.3 Destructor 与 `new[]`/`delete[]` 配对

```cpp
~MiniVector() {
    delete[] data_;
}
```

| 分配 | 释放 |
|---|---|
| `new int(42)` | `delete ptr;` |
| `new int[n]` | `delete[] ptr;` |

用户最初写过 `delete data_;`，后修正为 `delete[] data_;`。**错误配对是未定义行为**，即使普通断言测试全部通过，也不能证明内存管理正确。

> [!tip] `std::string` 为什么通常可以放心复制？
> 不是因为它“必然用了智能指针”，而是因为它本身是实现了正确复制和析构语义的**资源管理类**。一些实现对短字符串使用 SSO（Small String Optimization）。
>
> `std::unique_ptr` 和 `std::shared_ptr` 则各有不同的所有权与复制语义，不能把“自动释放资源”与“深拷贝”画等号。

---

# 5. Copy Assignment 与异常安全（实践扩展）

> [!note] 范围说明
> 以下关于异常安全与完整复制赋值的推导，是我们在讲义 *Deep Copy / Rule of Three* 基础上做的**动手扩展**，不是声称 Slides 逐条讲授了这些代码。

## 5.1 与 Copy Constructor 的根本区别

```cpp
MiniVector a(3);
MiniVector b(2);
a = b;  // a 已经拥有 3 个元素的动态数组
```

Copy Constructor 面对一个**尚未持有资源的新对象**；Copy Assignment 面对一个**已经持有资源的旧对象**。

因此赋值需要处理：
- 如何获得与右侧相同的新数据；
- 如何释放左侧旧资源；
- `a = a` 自我赋值；
- 中途分配失败时，左侧对象仍然有效。

## 5.2 你的第一版：大体正确，但提前改了 size_

```cpp
MiniVector& operator=(const MiniVector& b) {
    if (this == &b) return *this;

    size_ = b.size_;  // 这里过早修改了当前对象
    int* new_data = new int[b.size_];
    for (std::size_t i = 0; i < b.size_; ++i) {
        new_data[i] = b.data_[i];
    }
    delete[] data_;
    data_ = new_data;
    return *this;
}
```

**问题：** 如果 `new` 抛出 `std::bad_alloc`，对象的 `size_` 已经变大，但 `data_` 仍指向旧数组，违反“不变量（invariant）”：

```text
size_ 应该描述 data_ 所拥有数组的可用元素数。
```

## 5.3 第二版：先 Prepare，再 Commit

```cpp
MiniVector& operator=(const MiniVector& b) {
    if (this == &b) return *this;

    // Prepare：可能失败，但此时尚未修改 *this
    int* new_data = new int[b.size_];
    for (std::size_t i = 0; i < b.size_; ++i) {
        new_data[i] = b.data_[i];
    }

    // Commit：当前元素类型为 int，这些操作不会抛异常
    delete[] data_;
    data_ = new_data;
    size_ = b.size_;
    return *this;
}
```

对于**当前专门存 `int` 的类**，这具备 **Strong Exception Guarantee（强异常保证）**：发生异常时原对象保持不变。唯一可能抛异常的主要工作是 `new`，发生在修改当前对象之前；元素赋值 `int` 不抛异常。

> [!warning] 不要直接推广到 `MiniVector<T>`
> 如果 `T` 的拷贝赋值可能抛异常，那么在已经 `new T[n]` 之后、接管资源之前抛异常，可能泄漏新数组。泛型版本需要额外的 RAII/异常清理设计；“先分配再复制”不自动保证泛型异常安全。

---

# 6. Copy-and-Swap（实践扩展）

## 6.1 为什么能复用 Copy Constructor？

你的 `Copy Constructor` 已经实现了正确的深拷贝，`Destructor` 已经实现了正确的释放。Copy Assignment 能否将两个已验证的操作复用起来？

思路：
1. 使用 Copy Constructor 创建一份临时副本 `temp`；
2. 交换当前对象和临时副本持有的**资源指针与 size**；
3. 让临时副本离开作用域，其析构函数自动销毁**原来属于当前对象的旧数组**。

## 6.2 你亲手实现的 swap

```cpp
void swap(MiniVector& other) noexcept {
    std::size_t temp_size = size_;
    size_ = other.size_;
    other.size_ = temp_size;

    int* temp_data = data_;
    data_ = other.data_;
    other.data_ = temp_data;
}
```

这份实现是**正确的**：只交换整数与指针，不复制任何数组元素，不涉及新内存分配，因此可以标记 `noexcept`。

使用标准库可以简化：

```cpp
#include <utility>

void swap(MiniVector& other) noexcept {
    using std::swap;
    swap(size_, other.size_);
    swap(data_, other.data_);
}
```

## 6.3 你写出的 Copy-and-Swap

```cpp
MiniVector& operator=(const MiniVector& b) {
    if (this == &b) return *this;
    MiniVector c = b;  // 调用 Copy Constructor
    this->swap(c);     // 只交换资源拥有者
    return *this;      // c 离开作用域自动析构
}
```

这是本讲最值得保留的独立实现之一。

### 执行过程示例

```text
a : [1,2,3]          b : [100,200]

(1) MiniVector c = b;
    a -> heap A [1,2,3]
    b -> heap B [100,200]
    c -> heap C [100,200]

(2) a.swap(c);
    a -> heap C [100,200]
    b -> heap B [100,200]
    c -> heap A [1,2,3]

(3) 离开 operator=：~c()
    heap A 被释放；a 持有 heap C，b 仍持有 heap B。
```

**异常安全：** 创建 `c` 时若 `new` 失败，`a` 未被改变；创建成功后 `swap` 不抛异常，`c` 正常析构，形成强异常保证。

**自我赋值：** `a = a` 即使不提前检查，在当前实现里也能正确工作；提前检查只是避免不必要的深拷贝。

> [!important] Copy-and-Swap 的价值
> 不是只把代码压短，而是把复杂的资源生命周期管理转化为**复制一个正确对象 + 无异常交换 + 自动析构**，这是 RAII 的设计思想。

---

# 7. `= delete` 与 `= default`

**Slides 对应：`= delete` 第 37–40 页附近；`= default` 的细节属于课堂配套扩展。**

## 7.1 三种不同决定

| 写法 | 语义 |
|---|---|
| 不声明特殊成员函数 | 由 C++ 的隐式声明/定义/删除规则决定 |
| `= default` | 显式要求编译器提供相应的默认定义 |
| `= delete` | 该函数不可用于正常调用 |

注意：**`= default` 不等于“允许一切”**。若成员本身不能复制，默认复制构造函数仍可能被定义为 deleted。

## 7.2 `StudentRecord`：什么时候需要 `= default`？

```cpp
class StudentRecord {
private:
    std::string name_;
    std::vector<int> scores_;
public:
    StudentRecord(std::string name, std::vector<int> scores)
        : name_(std::move(name)), scores_(std::move(scores)) {}

    StudentRecord() = default;
};
```

显式写了**带参数的构造函数**后，编译器不会隐式声明默认构造函数；因此通过 `StudentRecord() = default;` 恢复默认构造能力。

**但没有必要**自己写复制构造、复制赋值、析构：`std::string` 和 `std::vector<int>` 已经拥有合适的值语义。这是 Rule of Zero。

## 7.3 `PasswordVault`：选择不允许复制

```cpp
class PasswordVault {
private:
    std::string secret_;
public:
    PasswordVault() = default;
    explicit PasswordVault(std::string secret)
        : secret_(std::move(secret)) {}

    PasswordVault(const PasswordVault&) = delete;
    PasswordVault& operator=(const PasswordVault&) = delete;
};
```

```cpp
PasswordVault a{"secret"};
// PasswordVault b = a;  // 编译错误：复制构造被删除
// PasswordVault c; c=a; // 编译错误：复制赋值被删除
```

这个例子说明**设计接口**可以控制某个操作是否合法；只写 `= delete` 并不自动解决真实密码管理所需的清理、访问控制等安全问题。

## 7.4 用 `static_assert` 检测类型能力

```cpp
#include <type_traits>

static_assert(std::is_copy_constructible_v<StudentRecord>);
static_assert(std::is_copy_assignable_v<StudentRecord>);

static_assert(!std::is_copy_constructible_v<PasswordVault>);
static_assert(!std::is_copy_assignable_v<PasswordVault>);
```

`static_assert` 是**编译期**检查；普通 `assert` 是启用断言时的**运行期**检查。

---

# 8. Rule of Zero 与 Rule of Three

**Slides 对应：PDF 第 43–44 页。**

## 8.1 Rule of Zero

**优先设计成无需自己编写复制、赋值、析构的类。**

```cpp
class StudentRecord {
    std::string name_;
    std::vector<int> scores_;
};
```

`std::string`、`std::vector` 自己管理资源，所以编译器提供的逐成员操作通常已经足够。

这不意味着“所有类型自动可复制”，而是说**对象可用的特殊成员函数应由其成员语义自然决定**。

## 8.2 Rule of Three

如果自己管理动态资源并需要自定义析构，就通常需要同时认真考虑：

```cpp
T(const T&);                // Copy Constructor
T& operator=(const T&);     // Copy Assignment
~T();                       // Destructor
```

为什么？
- 析构函数释放资源；
- 默认复制若复制同一个裸指针地址，两对象可能重复释放；
- 复制赋值还要释放左侧原资源并避免异常造成状态损坏。

> [!warning] 对讲义简化表述的语言规则补充
> Slides 在讲 Rule of Three 时，用了“编译器不能自动生成这些”的简化说法。严格说，在 C++17 中，**用户声明析构函数并不必然阻止隐式复制构造或复制赋值的生成**（某些隐式生成是被弃用的）；真正的问题通常是默认行为**不符合资源所有权语义**。另外，用户声明析构函数会抑制**隐式移动操作**的生成（移动语义细节留给 Lecture 13）。

## 8.3 `std::unique_ptr<int[]>` 又如何？

假设：

```cpp
#include <memory>

class UniqueArray {
    std::unique_ptr<int[]> data_;
    std::size_t size_ = 0;
};
```

`std::unique_ptr` 的复制构造与复制赋值被删除，所以编译器为 `UniqueArray` 隐式声明的复制操作不可用（会被定义为 deleted）。

这**不是**“编译器先浅拷贝，再检测到不安全”，而是：**其成员类型从语言层面不允许复制**。

如果希望这个包装类实现**深拷贝值语义**，必须自己定义复制行为：新申请数组，复制元素；但仍可以让 `unique_ptr` 自动释放资源，不必手写 `delete[]` 析构函数。

## 8.4 RAII 与复制语义不能混淆

| 类型 | 谁管理资源 | 复制语义 |
|---|---|---|
| `int*` 裸指针 | 自身不自动管理 | 复制地址 |
| `std::string` | 字符串类管理 | 独立的字符串值 |
| `std::vector<int>` | 容器管理 | 独立的元素序列 |
| `std::unique_ptr<T>` | 独占所有权 | 禁止复制 |
| `std::shared_ptr<T>` | 引用计数共享所有权 | 复制共享指针，通常指向同一对象 |

**资源自动释放 ≠ 深拷贝。** `shared_ptr` 是最典型的反例。

---

# 9. 可编译的完整参考实现和测试

> [!success] 本节验证情况
> 本文下面的完整程序已经使用 **C++17 / GCC** 实际编译运行，打开 `-Wall -Wextra -Wpedantic -Werror` 与 AddressSanitizer / UndefinedBehaviorSanitizer 后，输出 `All tests passed!`。包含深拷贝独立性、不同大小赋值、自我赋值、链式赋值、空数组赋值及复制能力的编译期断言。
>
> 此处将课堂练习实现整理为一份**参考代码**；逻辑来源于你完成的逐步版本，格式经过规范化。

```cpp
#include <cassert>
#include <cstddef>
#include <iostream>
#include <string>
#include <type_traits>
#include <utility>
#include <vector>
#include <memory>

class MiniVector {
private:
    std::size_t size_;
    int* data_;
public:
    explicit MiniVector(std::size_t n)
        : size_(n), data_(new int[n]{}) {}

    MiniVector(const MiniVector& other)
        : size_(other.size_), data_(new int[other.size_]) {
        for (std::size_t i = 0; i < size_; ++i) {
            data_[i] = other.data_[i];
        }
    }

    ~MiniVector() { delete[] data_; }

    void swap(MiniVector& other) noexcept {
        using std::swap;
        swap(size_, other.size_);
        swap(data_, other.data_);
    }

    MiniVector& operator=(const MiniVector& other) {
        if (this == &other) return *this;
        MiniVector temp = other;
        swap(temp);
        return *this;
    }

    int& operator[](std::size_t i) { return data_[i]; }
    const int& operator[](std::size_t i) const { return data_[i]; }
    std::size_t size() const { return size_; }
};

class StudentRecord {
private:
    std::string name_;
    std::vector<int> scores_;
public:
    StudentRecord() = default;
    StudentRecord(std::string name, std::vector<int> scores)
        : name_(std::move(name)), scores_(std::move(scores)) {}
    const std::string& name() const { return name_; }
    std::vector<int>& scores() { return scores_; }
    const std::vector<int>& scores() const { return scores_; }
};

class PasswordVault {
private:
    std::string secret_;
public:
    PasswordVault() = default;
    explicit PasswordVault(std::string secret)
        : secret_(std::move(secret)) {}
    PasswordVault(const PasswordVault&) = delete;
    PasswordVault& operator=(const PasswordVault&) = delete;
    const std::string& secret() const { return secret_; }
};

int main() {
    MiniVector a(3);
    a[0] = 1; a[1] = 2; a[2] = 3;
    MiniVector b = a;
    b[0] = 123;
    assert(a[0] == 1);
    assert(b[0] == 123);

    MiniVector c(2);
    c[0] = 100; c[1] = 200;
    a = c;
    assert(a.size() == 2 && a[0] == 100 && a[1] == 200);
    c[0] = 999;
    assert(a[0] == 100);
    a = a;
    assert(a.size() == 2 && a[0] == 100);
    b = a = c;
    assert(b.size() == 2 && b[0] == 999 && a[0] == 999);
    MiniVector empty(0);
    a = empty;
    assert(a.size() == 0);
    a = c;
    assert(a.size() == 2 && a[1] == 200);

    static_assert(std::is_default_constructible_v<StudentRecord>);
    static_assert(std::is_copy_constructible_v<StudentRecord>);
    static_assert(std::is_copy_assignable_v<StudentRecord>);
    StudentRecord s1{"Alice", {90,80,95}};
    StudentRecord s2 = s1;
    s2.scores()[0] = 10;
    assert(s1.scores()[0] == 90);
    StudentRecord s3;
    s3 = s1;
    assert(s3.scores()[0] == 90);

    static_assert(std::is_default_constructible_v<PasswordVault>);
    static_assert(!std::is_copy_constructible_v<PasswordVault>);
    static_assert(!std::is_copy_assignable_v<PasswordVault>);
    PasswordVault vault{"secret"};
    assert(vault.secret() == "secret");

    struct OwnsArray { std::unique_ptr<int[]> data; };
    static_assert(!std::is_copy_constructible_v<OwnsArray>);
    std::cout << "All tests passed!\n";
}
```

编译与执行（将代码保存为 `lecture12.cpp`）：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic -Werror \
    -fsanitize=address,undefined -fno-omit-frame-pointer -g \
    lecture12.cpp -o lecture12
./lecture12
```

预期输出：

```text
All tests passed!
```

> [!tip] 原型与真实生产代码的区别
> `MiniVector` 旨在训练裸指针所有权、特殊成员函数和异常安全。正式项目中，若只需要整数动态数组，应优先使用 `std::vector<int>`，而不是重复制造资源管理逻辑。

---

# 10. 真实错误复盘

这些不是假设练习，而是本轮学习中实际经历并修正过的问题。

| 阶段 | 起初代码 / 判断 | 问题 | 正确认识 |
|---|---|---|---|
| Deep Copy | `for (int i = 0; i < size_; ++i)` | `int` 与 `size_t` 类型不一致，可能产生 signed/unsigned 警告 | `std::size_t i` |
| Destructor | `delete data_;` | `new[]` 与 `delete` 错配，属于未定义行为 | 使用 `delete[] data_;` |
| Copy Assignment v1 | 先 `size_ = b.size_` 再 `new` | 分配异常时对象长度与真实数组不一致 | 准备成功后再提交新状态 |
| Copy Assignment v2 | 手写 prepare/commit | 对 `int` 正确，但实现步骤较多 | 可使用已验证的 Copy Constructor + `swap` |
| `swap` | 手动交换 `size_`、`data_` | 实现并无错误 | 简化为 `std::swap`；交换指针不是复制数组 |
| `std::string` | “因为用了智能指针才不会浅拷贝？” | 标准不要求 `std::string` 必须用智能指针 | 它自身提供正确的值复制和析构语义 |
| `unique_ptr` | “浅拷贝 `unique_ptr` 会报错” | 更准确说法是复制操作在类型层面被禁止 | 包含它的类默认复制构造不可用 |

## 10.1 从第一版到最终版的演进

```mermaid
flowchart TD
    A["Copy Constructor：new[] + 逐元素复制"] --> B["Destructor：delete[]"]
    B --> C["Copy Assignment v1"]
    C --> D["发现：过早更新 size_ 破坏异常安全"]
    D --> E["Copy Assignment v2：Prepare → Commit"]
    E --> F["swap：只交换指针和长度"]
    F --> G["Copy-and-Swap：复制临时对象 → swap → 自动析构"]
    G --> H["Rule of Three 完整实现"]
```

## 10.2 复盘真正想掌握的能力

- 看见一个类拥有 `T*`，先问：这是**拥有资源的指针**还是仅用于观察的指针？
- 看见复制构造函数，先问：是否需要**独立数据**？
- 看见赋值运算符，先问：当前对象已有的资源如何清理？
- 看见 `new`，先问：如果它抛异常，当前对象有没有被提前修改？
- 看见 `delete[]`，先问：是不是对应一块 `new[]` 得到的资源？
- 看见 `= default`，先问：所依赖的成员函数是否可用？
- 看见 `= delete`，先问：这是在表达哪一项**类型能力的禁止**？

---

# 11. 自测题与答案

### Q1：为什么 `Hero b = a;` 是复制构造，而不是赋值？

> [!answer]- 参考答案
> `b` 是在该语句中**第一次创建**；此处的 `=` 表示 copy-initialization。若 `b` 已构造完成后再执行 `b = a;`，才是 Copy Assignment。

### Q2：默认复制构造函数对 `int* data_` 做什么？

> [!answer]- 参考答案
> 复制指针地址，而不是申请新数组。对于拥有数组所有权的类，可能造成两个对象共享同一块内存及重复释放。

### Q3：为什么 `new int[n]` 必须搭配 `delete[]`？

> [!answer]- 参考答案
> 数组分配/释放形式需要匹配。`new[]` 配 `delete[]`；错配是未定义行为，不能仅靠 `assert` 判定正确性。

### Q4：你的第一版 `operator=` 为什么在 `new` 抛异常时会出现问题？

> [!answer]- 参考答案
> 提前写入 `size_`，使它不再与 `data_` 指向的旧数组长度一致。异常被抛出后，函数退出且未恢复不变量。

### Q5：Copy-and-Swap 如何释放左操作数的旧数组？

> [!answer]- 参考答案
> 先复制右操作数到临时对象 `temp`，再交换 `*this` 与 `temp` 的长度和数据指针。交换后 `temp` 持有原来属于左操作数的旧数组；函数返回时 `temp` 析构并释放它。

### Q6：`= default` 与不声明的区别是什么？

> [!answer]- 参考答案
> `= default` 明确请求默认定义；不声明时由隐式生成规则决定。例如，类已经有带参数的构造函数时，不会再隐式声明默认构造函数，`StudentRecord() = default;` 可显式提供默认构造。

### Q7：`StudentRecord` 不写 Copy Constructor，为何仍能安全复制？

> [!answer]- 参考答案
> 成员 `std::string`、`std::vector<int>` 已经各自定义正确的复制/析构语义，编译器生成的逐成员复制可以调用它们的复制构造函数。

### Q8：`std::unique_ptr<int[]>` 能不能默认深拷贝？

> [!answer]- 参考答案
> 不能。它禁止复制；含有它的类也不能自动得到可用的复制构造函数。如果要求包装类拥有深拷贝值语义，需要自己实现复制行为。

### Q9：Rule of Zero 与 Rule of Three 谁优先？

> [!answer]- 参考答案
> 优先 Rule of Zero：将资源管理委托给可靠的成员类型；当不得不自己拥有裸资源、写析构时，再依据 Rule of Three 明确实现复制构造和复制赋值。

### Q10：本讲为什么不实现 Move Constructor？

> [!answer]- 参考答案
> 这一份 PDF 的最后几页只是铺垫“复制可能浪费”的动机。Lecture 13 才专门学习值类别、右值引用与移动语义；课程笔记应保留这条边界。

---

# 12. 复习清单 / 下一讲衔接

- [x] 能区分六大特殊成员函数的职责。
- [x] 能解释默认复制构造与复制赋值的触发时机。
- [x] 能使用成员初始化列表初始化成员。
- [x] 能解释为何默认的裸指针复制可能不安全。
- [x] 能独立实现 `MiniVector` 的 Deep Copy。
- [x] 能正确配对 `new[]` 与 `delete[]`。
- [x] 能实现自我赋值安全的 Copy Assignment。
- [x] 能解释 Prepare/Commit 与 Strong Exception Guarantee。
- [x] 能实现 `swap` 与 Copy-and-Swap。
- [x] 能使用 `= default`、`= delete` 和编译期类型 traits。
- [x] 能正确解释 `std::string`、`std::vector` 与 `std::unique_ptr` 的复制行为。
- [x] 能辨认 Rule of Zero 和 Rule of Three 的适用场景。

> [!success] Lecture 12 归档
> 最有价值的不是背诵六个函数的签名，而是理解：**对象的复制语义必须与它的资源所有权一致；正确的特殊成员函数设计是 C++ 安全使用资源的基础。**
>
> **下一讲：** [Lecture 13 — Move Semantics](https://web.stanford.edu/class/cs106l/lectures/2026Fall-13-MoveSemantics.pdf)。现在只保留“移动可能避免昂贵复制”的动机，不提前展开实现。
