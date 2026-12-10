---
title: "CS106L Lecture 16 — RAII & Smart Pointers"
aliases:
  - "CS106L L16 RAII 与智能指针"
  - "Stanford CS106L 最后一讲"
course: Stanford CS106L
term: Fall 2026
lecture: 16
status: completed
language: zh-CN
source: "https://web.stanford.edu/class/cs106l/lectures/Fall2026-16-RAIISmartPointers.pdf"
tags:
  - cpp
  - cs106l
  - c++17
  - raii
  - smart-pointers
  - unique-ptr
  - shared-ptr
  - weak-ptr
  - mutex
  - cmake
  - rule-of-zero
  - obsidian-notes
---

# CS106L Lecture 16 — RAII & Smart Pointers

> [!info] 来源、范围和完成情况
> - **原始 Slides**：[Stanford CS106L Fall 2026 — Day 16: RAII & Smart Pointers](https://web.stanford.edu/class/cs106l/lectures/Fall2026-16-RAIISmartPointers.pdf)，**30 页**，Preston Seay & Emily Ai。
> - **原始讲义顺序**：Type Safety 回顾（2–4）→ RAII（5–13）→ Smart Pointers（14–22）→ Building C++ Projects（23–27）→ Recap / Final Project（28–30）。
> - **课后实践**：完成 `unique_ptr` 版 `Lunchbox`；分析 `shared_ptr` 循环引用；编写 `weak_ptr::lock()` 版 `Person::greetFriend()`；补学 `mutex` 与 `lock_guard` 的含义。
> - **实践状态**：`Lunchbox` 练习已完成；`Person` 练习的核心逻辑正确，最终版补齐了对象已销毁时的 `else` 分支。CMake 仅学习原理，**没有要求迁移既有 Visual Studio `.sln` 项目**。
> - 本笔记用「**Slides**」表示原始讲义内容，用「**课堂补充 / 实战复盘**」标出我们额外讨论的内容。

> [!abstract] 本讲的一句话
> **让资源的生命周期依附于对象的生命周期：由构造与析构保证获得和释放；用 `unique_ptr`、`shared_ptr`、`weak_ptr` 清楚表达独占、共享和非拥有观察的语义；尽量使用已有的 RAII 类型，避免无必要的手动资源管理。**

## 目录

1. [课程路线与 Type Safety 回顾](#1-课程路线与-type-safety-回顾)
2. [RAII 的动机：资源泄漏来自控制流](#2-raii-的动机资源泄漏来自控制流)
3. [RAII 的精确定义与适用边界](#3-raii-的精确定义与适用边界)
4. [从手写 MiniVector 走向 Rule of Zero](#4-从手写-minivector-走向-rule-of-zero)
5. [互斥锁与 lock_guard：补上的前置知识](#5-互斥锁与-lock_guard补上的前置知识)
6. [unique_ptr：独占所有权](#6-unique_ptr独占所有权)
7. [shared_ptr：共享所有权与引用计数](#7-shared_ptr共享所有权与引用计数)
8. [循环引用与 weak_ptr](#8-循环引用与-weak_ptr)
9. [weak_ptr::lock 与 mutex::lock 的区别](#9-weak_ptrlock-与-mutexlock-的区别)
10. [Building C++ Projects：g++、make、CMake](#10-building-c-projectsgmakecmake)
11. [课堂实战一：Lunchbox](#11-课堂实战一lunchbox)
12. [课堂实战二：Person 与 weak_ptr](#12-课堂实战二person-与-weak_ptr)
13. [完整可运行的 C++17 综合测试](#13-完整可运行的-c17-综合测试)
14. [容易出错的边界与工程判断](#14-容易出错的边界与工程判断)
15. [自测题及答案](#15-自测题及答案)
16. [课程结束：从基础语法到所有权设计](#16-课程结束从基础语法到所有权设计)

---

# Part I — 原始 Slides 的知识主线

## 1. 课程路线与 Type Safety 回顾

**对应 Slides 1–5**。

### 1.1 为什么上一讲的类型安全会出现在这一讲开头？

讲义用一个关于飞船速度调整的简化程序，说明：

```cpp
void adjustToCorrectSpeed() {
    int distanceToMars = getDistanceToMars();
    int speed = getSpeed(distanceToMars);

    if (speed < targetSpeed()) {
        speedUp();
    } else {
        slowDown();
    }
}
```

`int` 在 C++ 类型系统看来只是整数，却不表达“英里”“米”“牛顿秒”等**物理单位**。

讲义接着提及 Mars Climate Orbiter（火星气候轨道器）事故：英制与公制单位不一致，说明**类型匹配不一定代表语义匹配**。

> [!warning] 不要误读案例
> 上面的 `adjustToCorrectSpeed()` 是讲义的**教学示例**，不是对 NASA 实际软件源代码的引用。案例要表达的是“单位约束未编码进类型”这一类问题。

这与本讲的资源管理有什么联系？

- `int*` 本身没有说明**谁负责释放**它。
- `std::unique_ptr<T>` 则通过类型接口说明**独占所有权**。
- `std::shared_ptr<T>` 明确表达**共享所有权**。
- `std::weak_ptr<T>` 则表达**观察而不延长生命周期**。

**所有权也是类型系统可以帮助我们表达的约束。**

### 1.2 原始 Agenda

Slides 第 5 页给出三部分：

1. **RAII**
2. **Smart pointers**
3. **Building C++ projects**

本笔记先严格沿着此顺序，再整理课后实践。

---

## 2. RAII 的动机：资源泄漏来自控制流

**对应 Slides 6–8**。

### 2.1 水果的生命周期：Buy → Use → Compost

讲义用 `Fruit` 说明动态对象有三个阶段：

```cpp
Fruit* banana = new Fruit("banana"); // 获取
banana->getName();                    // 使用
delete banana;                         // 释放
```

若只执行：

```cpp
void lunch() {
    Fruit* banana = new Fruit("banana");
    banana->getName();
}
```

局部变量 `banana` 消失，但其所指向的堆对象**不会因为原始指针离开作用域而自动析构**，造成内存泄漏（Memory Leak）。

### 2.2 多个控制流出口会放大风险

讲义例子（格式稍整理）：

```cpp
void lunch(bool hungry) {
    Fruit* banana = new Fruit("banana");

    if (hungry) {
        return;                       // 跳过 delete
    }

    banana->getName();                // 这里可能抛出异常
    delete banana;
}
```

即使每次编写 `new` 时都记得在末尾加 `delete`，仍然容易遗漏：

- `return` 提前退出；
- 异常导致函数栈展开；
- 后续新增分支、异常路径、循环跳出等。

问题的本质是：**资源清理被绑定到了某一个程序执行路径，而不是绑定到生命周期。**

### 2.3 需要管理的不只是内存

Slides 第 8 页列出了四类资源：

| 资源 | 获取操作 | 释放操作 | 遗漏时的后果 |
|---|---|---|---|
| 堆内存 | `new` | `delete` | 内存泄漏 |
| 文件 | `open()` | `close()` | 文件句柄等资源未及时释放 |
| 互斥锁 | `lock()` | `unlock()` | 其他线程可能持续阻塞 |
| 网络连接 | `connect()` | `close()` | 连接及系统资源未及时释放 |

它们共同的问题是：**获取后必须有对应的释放机制**。

---

## 3. RAII 的精确定义与适用边界

**对应 Slides 9–13**。

### 3.1 Resource Acquisition Is Initialization

RAII = **Resource Acquisition Is Initialization**（资源获取即初始化）。

Slides 第 9 页给出的核心规则：

1. **构造函数（Constructor）负责获取资源。**
2. **析构函数（Destructor）负责释放资源。**

为什么有效？正常离开局部对象作用域时，C++ 会调用已完成构造对象的析构函数。

```text
进入作用域
   ↓
构造 RAII 对象 → 获取资源
   ↓
使用资源
   ↓
正常结束 / 提前 return / 异常栈展开
   ↓
析构 RAII 对象 → 释放资源
```

与手动清理相比，清理责任从“每条控制流路径”转为“一个对象的析构函数”。

### 3.2 Slides 中的 Lunchbox

第 10 页展示一个 RAII 包装类（原理同讲义）：

```cpp
class Lunchbox {
public:
    explicit Lunchbox(std::string name)
        : fruit(new Fruit(name)) {}

    ~Lunchbox() {
        delete fruit;
    }

private:
    Fruit* fruit;
};
```

调用：

```cpp
void lunch(bool hungry) {
    Lunchbox box("banana");

    if (hungry) {
        return;        // box 仍会析构
    }
}
```

`box` 在离开作用域时会自动析构，其析构函数释放 `Fruit`。这就解决了原始 `lunch()` 提前返回时遗漏 `delete` 的问题。

> [!warning] 讲义示例为了说明 RAII 而简化了复制问题
> `Lunchbox` 直接持有并删除 `Fruit*`，若继续使用编译器生成的**浅拷贝**，两个 `Lunchbox` 可能持有同一资源并重复释放。
>
> 正式设计要处理复制／移动语义（Rule of Five），或直接改用 `std::unique_ptr`（本讲后半部分）。

### 3.3 你以前其实已经在使用 RAII

Slides 第 11 页：

```cpp
{
    std::ifstream file("fruits.txt");
    // 使用文件
} // file 析构；文件被关闭
```

其他常见 RAII 类型：

- `std::vector<T>`：管理自己动态分配的存储；
- `std::string`：管理字符串资源；
- `std::ifstream` / `std::ofstream`：管理文件；
- `std::lock_guard<std::mutex>`：管理锁的**持有状态**；
- `std::unique_ptr<T>`：管理动态对象的独占所有权。

### 3.4 RAII 不是「任何情况下都会析构」

讲义把原理简化成“每条离开作用域的路径都会调用析构函数”。更精确地说：

- 正常离开作用域、`return`、正常异常栈展开：局部已构造对象会析构。
- `std::abort()`、进程被强制杀死、某些 `std::terminate()` 情况：**不保证正常栈展开**。
- 如果构造函数在完成构造前抛异常，该**完整对象的析构函数不会运行**；但已经构造完成的成员和基类会按规则清理。这也是推荐用 RAII 成员的重要原因。

**RAII 是普通 C++ 生命周期规则提供的强大保证，而不是操作系统级别的绝对保证。**

---

## 4. 从手写 MiniVector 走向 Rule of Zero

**课堂联系：[[CS106L_Lecture_12_Special_Member_Functions|Lecture 12]]、[[CS106L_Lecture_13_Move_Semantics|Lecture 13]]。**

你在之前的练习中写过：

```cpp
class MiniVector {
    std::size_t size_;
    int* data_;

public:
    explicit MiniVector(std::size_t n)
        : size_(n), data_(new int[n]{}) {}

    ~MiniVector() {
        delete[] data_;
    }
    // 还要认真设计复制构造、复制赋值、移动构造、移动赋值……
};
```

这**本身已经是 RAII**：构造获取资源，析构释放资源。

但由于自己拥有原始动态数组，还要处理：

- Deep Copy：复制时不能仅复制指针地址；
- Copy-and-Swap：赋值异常安全；
- Move Constructor：资源转移且让源对象安全可析构；
- Move-and-Swap：重用正确的移动、交换与析构逻辑。

### 4.1 Rule of Five：必要时自己管理资源

你已经完成过：

1. Destructor；
2. Copy Constructor；
3. Copy Assignment；
4. Move Constructor；
5. Move Assignment。

### 4.2 Rule of Zero：尽量让现成的 RAII 成员管理资源

```cpp
class MyNumbers {
public:
    explicit MyNumbers(std::size_t n) : data_(n) {}

private:
    std::vector<int> data_;
};
```

该类无需亲自管理 `new[]` / `delete[]`，也无需为通常的复制／移动行为编写五个特殊成员函数：`8std::vector<int>` 自己负责资源管理。

> [!important] 这一课与前两课的真实关系
> **学习 Rule of Five，是为了理解所有权风险；理解后，才能主动选择 Rule of Zero。**
>
> 能不用原始拥有指针时，不用原始拥有指针。能直接保存值时，优先保存值。

---

## 5. 互斥锁与 lock_guard：补上的前置知识

**Slides 12 提到锁；以下多线程解释是我们课后补上的背景知识。**

### 5.1 什么是线程？为什么会有数据竞争？

把线程理解成同一进程中**可以并发执行的指令序列**。多个线程能访问某些共享内存。

```cpp
int counter = 0;
```

两个线程同时执行：

```cpp
++counter;
```

直观上可理解为以下三个动作：

1. 读出 `counter`；
2. 对读出的数加一；
3. 写回 `counter`。

如果两个线程都读到旧值 `0`，可能都计算出 `1`，最终只写出 `1`，而不是预期的 `2`。

**标准语义更严格**：C++ 中两个线程未经同步地访问同一个非原子对象，且至少一个写入，会出现 **Data Race（数据竞争）**，属于**未定义行为**。所谓“最后可能等于 1”只是帮助理解错误交错的示意，不是标准所保证的结果。

### 5.2 Mutex：Mutual Exclusion

`std::mutex` 是**互斥量**，协调线程进入同一个临界区（Critical Section）。

```cpp
#include <mutex>

std::mutex mtx;

void increment() {
    mtx.lock();
    ++counter;
    mtx.unlock();
}
```

概念上，A 获得锁时，B 如果也尝试获得**同一把锁**，需要等待 A 释放。

> [!warning] 锁的保护依赖约定
> 它并不会自动把 `counter` 变成线程安全变量。所有可能冲突的访问都必须有一致的同步策略；如果其他代码绕过锁，仍可能有 Data Race。

### 5.3 Slides 的问题：提前 return 导致永久持锁

讲义的概念示例：

```cpp
fridgeLock.lock();

if (fridge.empty()) {
    return;                // 忘记 unlock
}

// 使用冰箱
fridgeLock.unlock();
```

此时函数返回，但锁还被持有；其他线程可能无法进入受保护的临界区。

### 5.4 用 lock_guard 将获取锁与作用域绑定

```cpp
void grabSnack() {
    std::lock_guard<std::mutex> guard(fridgeLock);

    if (fridge.empty()) {
        return;
    }

    // 使用冰箱
} // guard 析构，释放锁定状态
```

`std::lock_guard` 的构造过程负责获取锁，析构过程负责 `unlock()`。

**特别纠正一个容易误解的说法**：离开 `grabSnack()` 时析构的是 `guard`，不是 `fridgeLock` 对象本身。互斥量依然存在，只是恢复为未锁定状态。

### 5.5 完整 C++17 多线程示例

```cpp
#include <iostream>
#include <mutex>
#include <thread>

int counter = 0;
std::mutex mtx;

void increment() {
    for (int i = 0; i < 100000; ++i) {
        std::lock_guard<std::mutex> guard(mtx);
        ++counter;
    }
}

int main() {
    std::thread t1(increment);
    std::thread t2(increment);

    t1.join();
    t2.join();

    std::cout << counter << '\n'; // 200000
}
```

Linux / macOS GCC 或 Clang 常见编译命令：

```bash
g++ -std=c++17 -pthread main.cpp -o main
./main
```

- `std::thread`：启动执行序列；
- `join()`：等待对应线程结束；
- `std::lock_guard`：自动保护临界区及解锁。

> [!question]- 课后小问题：`counter` 原来是 9，执行 `foo()` 后会怎样？
> ```cpp
> void foo() {
>     std::lock_guard<std::mutex> guard(mtx);
>     ++counter;
>     if (counter == 10) return;
>     ++counter;
> }
> ```
>
> **答案**：`counter` 变成 10；`return` 离开作用域时 `guard` 析构并自动解锁；互斥量 `mtx` 本身没有被析构。这是我们在对话中已经确认的知识点。

---

# Part II — Smart Pointers（智能指针）

## 6. unique_ptr：独占所有权

**对应 Slides 14–16**。

讲义给出三种智能指针，它们都在：

```cpp
#include <memory>
```

| 类型 | 意义 | 是否复制拥有者 | 是否拥有资源 |
|---|---|---|---|
| `std::unique_ptr<T>` | 独占所有权 | 不允许 | 是 |
| `std::shared_ptr<T>` | 共享所有权 | 允许 | 是 |
| `std::weak_ptr<T>` | 观察共享对象 | 允许复制观察者 | **否** |

### 6.1 创建和使用

Slides 第 16 页：

```cpp
auto kiwi = std::make_unique<Fruit>("kiwi");
kiwi->getName();
```

`kiwi` 的类型是 `std::unique_ptr<Fruit>`，可以使用 `operator->` 访问对象。

`kiwi` 是一个**有析构函数的对象**，不是纯粹的地址变量。离开作用域后，由其析构逻辑负责释放所管理的 `Fruit`。

### 6.2 为什么不能复制？

```cpp
auto kiwi = std::make_unique<Fruit>("kiwi");
// auto twin = kiwi; // 编译错误：unique_ptr 不可复制
```

如果复制意味着复制同一个地址并产生两个自称独占的所有者，就会出现所有权冲突。因此 `unique_ptr` **明确禁用复制**。

### 6.3 可以移动：转移而非复制对象

```cpp
auto kiwi = std::make_unique<Fruit>("kiwi");
auto friendKiwi = std::move(kiwi);

assert(!kiwi);          // 移动后的 unique_ptr 为空
assert(friendKiwi);     // 新所有者接管资源
```

```text
移动前：kiwi ───> Fruit("kiwi")
移动后：kiwi ───> nullptr
        friendKiwi ───> Fruit("kiwi")
```

这与我们在 `MiniVector` 中实现的移动构造是一致的：**移动的是资源所有权，而不是逐元素复制对象**。

注意 `std::move` 只是类型转换；真正的转移由 `unique_ptr` 的移动构造或移动赋值实现。

### 6.4 为什么推荐 make_unique？

讲义强调：优先通过 `std::make_unique<T>(args...)` 创建独占对象，而不是显式手写 `new`。

```cpp
auto p = std::make_unique<Fruit>("apple");
```

这能让创建对象与建立所有权的过程更清楚；绝不是说底层永远不发生动态分配，而是**动态分配由标准库包装完成**。

### 6.5 unique_ptr 数组不等于 vector

```cpp
auto a = std::make_unique<int[]>(5);
a[0] = 42;
```

`std::unique_ptr<int[]>` 能管理数组并在析构时使用匹配的删除形式。但它没有 `std::vector<int>` 的 `size()`、扩容等完整容器功能。

对于需要日常访问、动态改变大小和复制值的整数数组，通常优先：

```cpp
std::vector<int> a(5);
```

### 6.6 搬运资源后还要检查状态

```cpp
Lunchbox a("banana");
Lunchbox b = std::move(a);
```

`a` 仍是一个合法可析构对象，但如果它内部的 `unique_ptr` 已经空了，就不能直接通过其空指针访问 `Fruit`。**对象有效**不代表**对象仍然拥有原资源**。

---

## 7. shared_ptr：共享所有权与引用计数

**对应 Slide 17**。

### 7.1 make_shared 与复制所有权

```cpp
auto pineapple = std::make_shared<Fruit>("pineapple"); // count = 1
{
    auto roommate = pineapple;                       // count = 2
    auto otherRoommate = pineapple;                  // count = 3
}                                                    // count = 1
pineapple = nullptr;                                 // count = 0，销毁 Fruit
```

复制 `shared_ptr` **没有深拷贝 `Fruit`**，而是产生一个新的共享拥有者。

内部由共享所有权控制信息（控制块）记录强引用计数。最后一个共享拥有者消失时，`Fruit` 被析构。

### 7.2 `use_count()` 是在观察什么？

```cpp
auto a = std::make_shared<Fruit>("apple");
assert(a.use_count() == 1);

auto b = a;
assert(a.use_count() == 2);
```

`use_count()` 读出**当前强拥有者的数量**。`weak_ptr` 不增加这个强引用计数。

> [!note] 多线程中的 `use_count()`
> 在并发环境下，计数可能随其他线程操作变化。它适合观察和调试，但不应被当作需要同步保证的通用判断条件。

### 7.3 为什么不要一概改用 shared_ptr？

`shared_ptr` 虽然支持多个拥有者，但有代价：

- 共享所有权使生命周期不再由单个明确对象决定；
- 引用计数需要维护；
- 可能形成**循环引用**。

**默认先考虑值对象或 `unique_ptr`；确实需要多个独立所有者共同保持对象存活时，才考虑 `shared_ptr`。**

---

## 8. 循环引用与 weak_ptr

**对应 Slides 18–19**。

### 8.1 Fruit Salad Cycle：两个 shared_ptr 互相拥有

原始 Slides 示例：

```cpp
struct SaladFruit {
    std::shared_ptr<SaladFruit> neighbour;
};

void makeSalad() {
    auto apple  = std::make_shared<SaladFruit>();
    auto orange = std::make_shared<SaladFruit>();

    apple->neighbour = orange;
    orange->neighbour = apple;
}
```

函数退出前：

```text
局部 apple ────────> Apple ──shared_ptr──> Orange
                         ^                │
                         └──shared_ptr────┘
局部 orange ───────> Orange
```

每个对象有 2 个强拥有者：一个局部变量、一个对方内部的 `shared_ptr`。

当函数结束，两个局部变量都析构，两个对象的强引用计数**分别由 2 变成 1**。

但各自还被对方持有，强计数不会归零。对象都无法释放，形成 **Circular Reference（循环引用）泄漏**。

> [!important] 最关键的区别
> **“外部还能否访问到对象”和“共享引用计数是否归零”是不同的事情。**
>
> `shared_ptr` 的引用计数机制不等价于能够回收循环图的垃圾回收器。

### 8.2 weak_ptr：观察但不负责保活

讲义改用：

```cpp
struct SaladFruit {
    std::weak_ptr<SaladFruit> neighbour;
};
```

这样对象之间的关联不再为双方增加强引用计数。

当局部 `shared_ptr` 消失时，对象可以正常析构，即使还有外部 `weak_ptr` 指向其控制信息。

### 8.3 安全访问：`weak_ptr::lock()`

```cpp
std::weak_ptr<Fruit> observer = someSharedFruit;

if (auto strong = observer.lock()) {
    // strong 是一个有效的 shared_ptr，访问 Fruit
    strong->getName();
} else {
    // 被管理对象已经不再存在
}
```

**`lock()` 返回一个 `shared_ptr`**：

- 目标仍存在 → 成功取得一个新的共享所有者；
- 目标已销毁 → 返回空 `shared_ptr`。

成功获取的局部 `strong` 在其自身存活期间保证所观察的对象不会因为最后一个原始拥有者消失而被销毁。

### 8.4 Human Reference Count（Slides 20–21）

讲义用课堂参与者站立／举手模拟强拥有和弱观察。

```cpp
auto me = std::make_shared<Fruit>("pineapple"); // strong = 1
auto frontRow = me;                               // strong = 2
std::weak_ptr<Fruit> backRow = me;                // strong = 2
{
    auto leftSide = me;                           // strong = 3
}                                                 // strong = 2
frontRow = nullptr;                               // strong = 1
me = nullptr;                                     // strong = 0，Fruit 析构
auto check = backRow.lock();                      // check 为空
```

**关键结果**：`backRow` 这个弱观察者并没有因为对象销毁而成为悬空的可解引用原始指针；`lock()` 能安全地报告被管理对象已不在。

**Slide 22** 还有 Pass the Fruit 课堂互动活动：用实际传递拥有权的方式理解智能指针。

---

## 9. weak_ptr::lock 与 mutex::lock 的区别

**课堂补充：你特别提出并澄清的问题。**

Lecture 16 恰好用了两种名字相同、语义完全不同的 `lock()`：

| | `std::mutex::lock()` | `std::weak_ptr<T>::lock()` |
|---|---|---|
| 功能 | 获取互斥量锁定状态 | 尝试获得强拥有者 `shared_ptr<T>` |
| 目标 | 同步线程、保护临界区 | 管理对象生命周期与安全观察 |
| 是否使其他线程等待本把互斥量 | 可能 | 不会因为该操作而获取这类互斥锁 |
| 成功后得到 | 持有锁定状态 | 可能非空的 `shared_ptr<T>` |
| 退出时如何释放 | `unlock()`，通常交给 `lock_guard` | 返回的 `shared_ptr` 离开作用域自动释放其所有权份额 |
| 头文件 | `<mutex>` | `<memory>` |

> [!tip] 快速记忆
> - `mutex.lock()`：**进入只能轮流访问的临界区**。
> - `weak_ptr.lock()`：**尝试把旁观者升级为暂时的拥有者**。
>
> 两者同名，**不能根据单词 `lock` 推导它们有相同的功能**。

---

# Part III — Building C++ Projects

## 10. Building C++ Projects：g++、make、CMake

**对应 Slides 23–27**。

### 10.1 小程序可以用一条编译命令

讲义第 24 页：

```bash
g++ -std=c++20 main.cpp -o main
```

- `g++`：编译器驱动；
- `-std=c++20`：指定语言标准；
- `main.cpp`：源文件；
- `-o main`：输出文件名。

> [!note] 为什么 Slides 用 C++20，而练习用 C++17？
> 原始 Slides 用 C++20 示范构建；本讲三个智能指针和 `std::lock_guard` 等核心练习均可用 C++17。`std::make_unique` 自 C++14 可用，`std::make_shared` 更早已有。

项目一旦涉及多个源文件、依赖库、构建选项，就不适合长期依赖手写又长又容易出错的编译命令。

### 10.2 Makefile：定义目标与命令

Slides 第 25 页的教学版 Makefile：

```makefile
CXX = g++
CXXFLAGS = -std=c++20
SRCS = $(wildcard *.cpp)

all:
	$(CXX) $(CXXFLAGS) $(SRCS) -o main

clean:
	rm -f main
```

终端执行：

```bash
make
make clean
```

其中：

- `CXX`：编译器；
- `CXXFLAGS`：编译标志；
- `SRCS`：从当前目录收集 `.cpp`；
- `all`：构建目标；
- `clean`：清理生成结果。

**注意 Makefile 配方命令前通常是 Tab，而不是普通空格。**

> [!warning] 不要误认为这个示例已经实现真正的增量编译
> Slides 旁边强调 make 可以只重建发生改变的部分，但上面这个 `all` 规则没有为源文件／目标文件建立依赖，也没有编译 `.o` 中间文件。
>
> **因此它只是入门级一次性编译脚本**，并不展示真正的“某个 `.cpp` 变更，只重编相关目标文件”的规则。

### 10.3 什么叫编译、链接、构建系统？

```text
main.cpp   → main.o ──┐
Person.cpp → Person.o ─┼→ 链接 → 可执行程序
其他源文件 → other.o ──┘
```

- **Compilation（编译）**：将源文件编译成目标文件（典型扩展名 `.o` / `.obj`）。
- **Linking（链接）**：把目标文件及所需库合并为可执行程序或动态库。
- **Build System（构建系统）**：规定依赖关系和执行顺序，自动运行编译、链接、生成等步骤。

### 10.4 CMake：描述项目并生成构建系统

Slides 第 26 页的简化 `CMakeLists.txt`：

```cmake
cmake_minimum_required(VERSION 3.10)
project(orchard)
set(CMAKE_CXX_STANDARD 20)
file(GLOB SRC_FILES "*.cpp")
add_executable(main ${SRC_FILES})
```

原始 Slides 的命令流程：

```bash
mkdir build
cd build
cmake ..
make
./main
```

**CMake 主要承担配置和生成构建规则的工作，不是 C++ 编译器本身。**

在常见现代环境中还可以写成：

```bash
cmake -S . -B build
cmake --build build
```

这种方式适配不同构建后端，而不必假设一定生成 GNU Makefile。

> [!note] 额外工程补充
> `file(GLOB ...)` 在 Slides 中为了精简演示很方便，但在正式项目中，显式列出源文件通常更容易保证依赖和版本控制的可预期性。

### 10.5 对 Visual Studio `.sln` 项目的实际选择

**这属于我们课后关于环境的讨论，并非 Slides 的具体教程。**

你当前使用的是 Visual Studio 的传统 C++ 项目，包含：

```text
project.sln
project.vcxproj
```

这里：

- `.sln`：解决方案组织；
- `.vcxproj`：传统 MSBuild 项目配置；
- `CMakeLists.txt`：另一种项目构建描述方式，不是给现有 `.vcxproj` 随意添加就会自动生效的文件。

**学习 CMake 的原理 ≠ 必须把现有项目迁移到 CMake。**

已经决定：继续使用熟悉的 Visual Studio 完成 C++ 练习；CMake / VS Code 的工具链配置暂不作为课程收尾门槛。

实践上只要懂得：

1. 哪些 `.cpp` 会被编译；
2. 哪些头文件被包含；
3. 需要链接什么库；
4. 报错发生在编译还是链接阶段；
5. 如何让构建过程可重复。

具体配置工作可以让 Agent 协助，但**应能检查最终结果是否合理、可维护**。

**Slide 27**：Build an Orchard 课堂活动，目的是尝试项目构建。

### 10.6 Slides 最后两页

- **Slide 28**：总结 RAII、三种智能指针、`make_unique` / `make_shared`、make 与 CMake。
- **Slide 29**：Final Project — 使用多媒体库制作图形程序的示例。
- **Slide 30**：Goodbye；讲师的课程结束寄语。

---

# Part IV — 我们的实际练习与讨论

## 11. 课堂实战一：Lunchbox

### 11.1 你自己最初写出的实现

你使用 `std::make_unique<Fruit>`，并且**没有手写 Destructor 或 Move Constructor**：

```cpp
class Lunchbox {
private:
    std::unique_ptr<Fruit> fruit_;

public:
    explicit Lunchbox(std::string name) {
        fruit_ = std::make_unique<Fruit>(name);
    }

    const std::string& getName() const {
        return fruit_->getName();
    }

    bool empty() const noexcept {
        if (!fruit_) return true;
        return false;
    }
};
```

你正确指出：

> 不需要手写 Move Constructor，标准库的智能指针会自己帮我实现（就像容器可以自己析构一样）。

这一理解方向正确，进一步要区分：

1. **编译器**可以为 `Lunchbox` 隐式生成移动构造函数；
2. `std::unique_ptr<Fruit>` 的移动构造负责转移它内部管理对象的所有权。

也就是说，并不是 `unique_ptr` “替外层类写了函数”，而是**外层类的编译器生成操作可以调用成员对象已有的移动操作**。

### 11.2 更惯用的版本

```cpp
class Lunchbox {
private:
    std::unique_ptr<Fruit> fruit_;

public:
    explicit Lunchbox(std::string name)
        : fruit_(std::make_unique<Fruit>(std::move(name))) {}

    bool empty() const noexcept {
        return !fruit_;
    }

    const std::string& getName() const {
        assert(fruit_); // 对调用者提出的前置条件（仅调试构建有效）
        return fruit_->getName();
    }
};
```

两个改进点：

- 使用 **Member Initializer List** 直接初始化 `fruit_`；
- 用 `std::move(name)` 使已经以值传入的字符串参数向后移动，避免中间不必要的复制。

更短的：

```cpp
bool empty() const noexcept { return !fruit_; }
```

语义与你的原版完全相同。

### 11.3 编译器自动生成了什么？

```cpp
#include <type_traits>

static_assert(std::is_move_constructible_v<Lunchbox>);
static_assert(std::is_move_assignable_v<Lunchbox>);
static_assert(!std::is_copy_constructible_v<Lunchbox>);
static_assert(!std::is_copy_assignable_v<Lunchbox>);
```

对这个没有自行声明特殊成员函数的 `Lunchbox`，以上断言成立。

> [!warning] 自动生成移动函数有条件
> 如果你额外**自行声明**了析构函数、某些复制操作，隐式移动操作的生成规则可能改变。不能无限推广为“只要成员中有 `unique_ptr`，外层类就无条件自动可移动”。

### 11.4 移动之后的安全问题

```cpp
Lunchbox a("banana");
Lunchbox b = std::move(a);

assert(a.empty());
assert(b.getName() == "banana");
```

此时 `a` 是**有效但为空**的对象，不能直接：

```cpp
// a.getName(); // 通过空 unique_ptr 解引用，未定义行为
```

针对这种设计，可以：

- 规定 `getName()` 前置条件是 `!empty()`；
- 在调试版本使用断言；
- 或重新设计 API，用 `std::optional` 表示“可能没有名字”（若按值返回字符串则会产生副本）。

**这与 [[CS106L_Lecture_14_Optional_and_Type_Safety|Lecture 14/15 的 Optional & Type Safety]] 自然衔接。**

---

## 12. 课堂实战二：Person 与 weak_ptr

### 12.1 先预测循环引用（你答对了三个问题）

```cpp
struct Person {
    std::string name;
    std::shared_ptr<Person> friend_;

    explicit Person(std::string n) : name(std::move(n)) {}
};

int main() {
    auto alice = std::make_shared<Person>("Alice");
    auto bob = std::make_shared<Person>("Bob");

    alice->friend_ = bob;
    bob->friend_ = alice;

    std::cout << alice.use_count() << '\n';
    std::cout << bob.use_count() << '\n';
}
```

课堂三个问题及你的答案：

| 问题 | 正确答案 | 理由 |
|---|---|---|
| 两个 `use_count()` 输出多少？ | `2`、`2` | 各有一个局部拥有者和一个对方的成员拥有者 |
| `main` 结束后对象会析构吗？ | **不会** | 强引用计数都从 2 降到 1，环仍然持有自己 |
| 把 `friend_` 改成 `weak_ptr` 呢？ | 都是 **1**，对象会析构 | 弱观察者不延长生命周期 |

### 12.2 你写出的 greetFriend 核心逻辑

你的代码：

```cpp
void greetFriend() const {
    auto Friend = friend_.lock();
    if (Friend) {
        std::cout << "Hello, " << Friend->name << std::endl;
    }
}
```

它的**核心所有权用法是正确的**：`lock()` → 验证成功 → 安全访问。

唯一未满足完整题目要求的是：**未处理朋友已经销毁的分支**。

### 12.3 补齐后的完整实现

```cpp
struct Person {
    std::string name;
    std::weak_ptr<Person> friend_;

    explicit Person(std::string n)
        : name(std::move(n)) {}

    void greetFriend() const {
        auto friendPtr = friend_.lock();

        if (friendPtr) {
            std::cout << "Hello, " << friendPtr->name << "!\n";
        } else {
            std::cout << "My friend is gone.\n";
        }
    }
};
```

测试：

```cpp
auto alice = std::make_shared<Person>("Alice");
{
    auto bob = std::make_shared<Person>("Bob");
    alice->friend_ = bob;
    alice->greetFriend(); // Hello, Bob!
}
alice->greetFriend();     // My friend is gone.
```

关键生命周期：

1. `bob` 存活时，`alice->friend_` 是弱观察者，`lock()` 可以取得新的临时 `shared_ptr`。
2. `greetFriend()` 结束时，该临时共享拥有者析构，强计数恢复。
3. `bob` 离开其作用域后，若没有其他强拥有者，`Bob` 被析构。
4. 再次 `lock()` 得到空 `shared_ptr`，正确执行 `else`。

**不要直接解引用 `weak_ptr`；使用 `lock()` 的结果，而不是先看 `expired()` 再假设对象一直存在。**

---

## 13. 完整可运行的 C++17 综合测试

以下是将上面两个练习整理到**一个文件**的复习版本。它是学习用程序，不依赖 CMake，可直接放进现有 Visual Studio C++ 项目。

```cpp
#include <cassert>
#include <iostream>
#include <memory>
#include <string>
#include <type_traits>
#include <utility>

class Fruit {
public:
    explicit Fruit(std::string name)
        : name_(std::move(name)) {}

    const std::string& getName() const {
        return name_;
    }

private:
    std::string name_;
};

class Lunchbox {
public:
    explicit Lunchbox(std::string name)
        : fruit_(std::make_unique<Fruit>(std::move(name))) {}

    bool empty() const noexcept {
        return !fruit_;
    }

    const std::string& getName() const {
        assert(fruit_);
        return fruit_->getName();
    }

private:
    std::unique_ptr<Fruit> fruit_;
};

struct Person {
    std::string name;
    std::weak_ptr<Person> friend_;

    explicit Person(std::string n)
        : name(std::move(n)) {}

    void greetFriend() const {
        if (auto friendPtr = friend_.lock()) {
            std::cout << "Hello, " << friendPtr->name << "!\n";
        } else {
            std::cout << "My friend is gone.\n";
        }
    }
};

static_assert(std::is_move_constructible_v<Lunchbox>);
static_assert(std::is_move_assignable_v<Lunchbox>);
static_assert(!std::is_copy_constructible_v<Lunchbox>);
static_assert(!std::is_copy_assignable_v<Lunchbox>);

int main() {
    // Exercise 1: unique_ptr + 隐式生成的 Move Constructor
    Lunchbox a("banana");
    assert(!a.empty());
    assert(a.getName() == "banana");

    Lunchbox b = std::move(a);
    assert(a.empty());
    assert(!b.empty());
    assert(b.getName() == "banana");

    // Exercise 2: weak_ptr 不增加共享强引用计数
    auto alice = std::make_shared<Person>("Alice");
    {
        auto bob = std::make_shared<Person>("Bob");
        alice->friend_ = bob;
        assert(bob.use_count() == 1);
        alice->greetFriend();
        assert(bob.use_count() == 1);
    }
    alice->greetFriend();

    std::cout << "All tests passed!\n";
}
```

在 GCC / Clang 环境可尝试：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic main.cpp -o main
./main
```

预期输出：

```text
Hello, Bob!
My friend is gone.
All tests passed!
```

> [!note] 关于 assert
> `assert` 在定义 `NDEBUG` 时可能失效。如果设计要求**所有构建配置下**都阻止空对象访问，应考虑异常、返回 Optional 或其他完整接口约束，而不是仅依赖断言。

---

## 14. 容易出错的边界与工程判断

| 易错理解 | 更准确的说法 |
|---|---|
| “RAII 就是智能指针” | 智能指针是 RAII 的一种应用；文件、锁也可以是 RAII 资源。 |
| “作用域结束时资源一定释放” | 正常作用域退出与栈展开有保证；强制终止进程等是例外。 |
| “`lock_guard` 析构会销毁 mutex” | 析构 `guard` 只负责解锁；它不拥有并销毁 `mutex`。 |
| “`weak_ptr.lock()` 是在加互斥锁” | 它是尝试获取 `shared_ptr`；与 `mutex.lock()` 无关。 |
| “`shared_ptr` 复制会复制对象” | 复制的是共享拥有者；原 `T` 对象不因此深拷贝。 |
| “有 shared_ptr 就永远不会内存泄漏” | 强引用环会让计数无法归零。 |
| “weak_ptr 观察对象所以保证它一直存活” | 弱指针不延长生命周期；每次需要访问时应 `lock()`。 |
| “unique_ptr 的移动复制了资源” | 移动是**所有权转移**，不是复制被管理对象。 |
| “有 unique_ptr 成员就必须手写 Move Constructor” | 如果满足隐式生成条件，编译器可组合成员的移动操作。 |
| “用了 unique_ptr 就不能访问空状态” | 移动后依然可能为空，访问前必须满足接口前置条件。 |
| “`make_unique` 永远不分配堆内存” | 它仍可能动态分配；只是让标准库自动管理资源与异常安全。 |
| “既然学了 CMake 就应该迁移 VS 项目” | 构建系统是工程工具，学会读懂和使用即可；无须为课程强制迁移。 |

### 实际项目中如何选资源管理方式？

先问自己以下四个问题：

1. **真的需要动态分配吗？** 能作为普通值／成员对象就直接保存。
2. **是否只有一个明确的拥有者？** 优先 `unique_ptr`。
3. **是否必须让多个独立拥有者共同延长生命周期？** 再考虑 `shared_ptr`。
4. **是否只是访问／观察别人的对象？** 可视场景使用引用、指针或 `weak_ptr`；`weak_ptr` 只适用于由 `shared_ptr` 管理的共享生命周期场景。

---

# Part V — 自测与整门课回顾

## 15. 自测题及答案

> [!question]- Q1. 为什么 RAII 能应对 `return` 和异常？
> 因为资源被 RAII 对象管理，正常离开作用域或异常栈展开时对象析构，资源释放职责由析构函数完成，而不是依赖执行到某一行 `delete` / `unlock`。

> [!question]- Q2. `std::unique_ptr<Fruit> a` 能否直接 `auto b = a`？为什么？
> 不行。`unique_ptr` 不能复制，因为语义是独占所有权；可以 `auto b = std::move(a)` 转移所有权。

> [!question]- Q3. `std::move(a)` 是否自己执行了 `delete` 或移动内存？
> 不会。`std::move` 是类型转换表达式；实际资源转移由被选中的移动构造／移动赋值实现。

> [!question]- Q4. `shared_ptr` 两人互相拥有时，局部变量消失为何还会泄漏？
> 因为每个对象内部的 `shared_ptr` 仍然是对方的强拥有者，强引用计数保持非零，双方都无法析构。

> [!question]- Q5. `weak_ptr` 会不会增加 `shared_ptr.use_count()`？
> 不会。它是非拥有观察者，不增加**强**引用计数。

> [!question]- Q6. `weak_ptr::lock()` 得到的是什么？
> 得到 `shared_ptr`；目标还活着则非空，目标已销毁则为空。非空的返回对象在其存活期间成为一个临时共享拥有者。

> [!question]- Q7. `mutex::lock()` 与 `weak_ptr::lock()` 是同一个概念吗？
> 不是。前者是互斥同步；后者是试图取得对象的共享所有权。

> [!question]- Q8. `lock_guard` 离开作用域时会销毁互斥量对象吗？
> 不会。析构 `lock_guard` 会释放互斥量的**锁定状态**；互斥量对象的生命周期由它自己的所有者和作用域控制。

> [!question]- Q9. 为什么含有 unique_ptr 成员的 Lunchbox 可以自动获得 Move Constructor，却不能复制？
> 编译器可以在满足隐式移动生成条件时为外层类生成移动操作，它调用成员 `unique_ptr` 的移动构造；但 `unique_ptr` 的复制操作被删除，外层类相应的复制操作也不可用。

> [!question]- Q10. `Lunchbox b = std::move(a);` 后访问 `a.getName()` 是否总是安全？
> 不是。具体实现中 `a.fruit_` 已为空，如果 `getName()` 直接解引用会出现未定义行为。应该先判断 `empty()` 或设计更安全的接口。

> [!question]- Q11. 为什么有时 `std::vector<T>` 比 `std::unique_ptr<T[]>` 更合适？
> `vector` 已提供容量、大小、元素管理、复制与移动等容器语义；`unique_ptr<T[]>` 只负责动态数组所有权，更接近底层资源包装。

> [!question]- Q12. Makefile 的作用是否等于 CMake 的作用？
> 不完全相同。Makefile 是构建规则的一种表达，`make` 负责执行；CMake 描述项目并配置／生成适合所选构建后端的规则。CMake 不等于 C++ 编译器。

### 复习检查清单

- [x] 能解释资源为什么需要获取—使用—释放的生命周期。
- [x] 知道提前 `return` 和异常为什么会跳过手动清理。
- [x] 理解 RAII 与作用域退出时析构函数的联系。
- [x] 能将曾经的 `MiniVector` 理解为手写 RAII 管理类。
- [x] 能解释 Rule of Zero 的价值。
- [x] 能使用 `make_unique` 并正确移动 `unique_ptr`。
- [x] 能判断 `shared_ptr` 的强引用计数。
- [x] 能说明循环引用为什么会泄漏。
- [x] 能使用 `weak_ptr::lock()` 安全尝试访问对象。
- [x] 能区分 `mutex::lock()` 与 `weak_ptr::lock()`。
- [x] 理解 `std::lock_guard` 自动解锁的机制。
- [x] 理解编译／链接／构建系统的区别。
- [x] 知道 CMake 与现有 Visual Studio `.sln` 可以作为不同构建工作流存在。

---

## 16. 课程结束：从基础语法到所有权设计

这门课真正连贯的主线，不是背一组 C++ 语法，而是逐渐建立一套**能预测对象行为、能表达接口约束、能判断代码设计代价**的思维方式。

| 学习阶段 | 核心问题 | 主要工具 |
|---|---|---|
| 基础类型、引用、容器 | 数据是什么？如何传递、存储和访问？ | Types、References、Containers |
| 迭代器、算法、Lambda | 如何更抽象地描述对数据的操作？ | Iterators、Algorithms、Lambdas |
| 类、模板与多态 | 如何组织行为、复用接口？ | Classes、Inheritance、Templates |
| 特殊成员函数 | 对象复制或析构时会发生什么？ | Copy Constructor、Destructor、Rule of Three |
| 移动语义 | 如何避免昂贵的无必要复制？ | `T&&`、`std::move`、Rule of Five |
| 类型安全 | 如何在接口中表达合法状态及失败？ | `std::optional`、`enum class` |
| RAII 与智能指针 | 谁拥有资源？谁负责释放？ | `unique_ptr`、`shared_ptr`、`weak_ptr`、Rule of Zero |
| 工程构建 | 如何让程序可重复编译、链接、维护？ | Make、CMake、Visual Studio |

> [!success] 最后一讲值得留下的结论
> 最初：**“如何正确写 `new` 和 `delete`？”**
>
> 学完特殊成员函数：**“如何防止复制、赋值、移动时破坏资源所有权？”**
>
> 学完 RAII / 智能指针：**“为什么不把资源交给已经正确管理生命周期的标准库对象？”**
>
> **学习底层机制，是为了能做出更高层、更安全的设计选择。**

**相关笔记：**

- [[CS106L_Lecture_07_Classes_Inheritance_and_Virtuality|Lecture 7 — Classes]]
- [[CS106L_Lecture_12_Special_Member_Functions|Lecture 12 — Special Member Functions]]
- [[CS106L_Lecture_13_Move_Semantics|Lecture 13 — Move Semantics]]
- [[CS106L_Lecture_14_Optional_and_Type_Safety|Lecture 14/15 — Optional & Type Safety]]
- [[CS106L_Project_01_Ispell_Obsidian_Review|Project 1 — Ispell]]

**课程官方 Slides：** https://web.stanford.edu/class/cs106l/lectures/Fall2026-16-RAIISmartPointers.pdf
