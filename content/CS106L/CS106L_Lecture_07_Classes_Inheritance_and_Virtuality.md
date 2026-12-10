---
title: "CS106L Lecture 7 — Classes, Inheritance and Virtuality"
aliases:
  - "CS106L L7 类、继承与虚函数"
  - "CS106L Lecture 7"
course: "Stanford CS106L Fall 2026"
lecture: 7
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-07-Classes.pdf"
tags:
  - cpp
  - CS106L
  - Cpp17
  - classes
  - encapsulation
  - inheritance
  - polymorphism
  - virtual
  - oop
  - programming-notes
  - cpp-practice
  - object-slicing
  - const-correctness
status: completed-and-reviewed
---

# CS106L Lecture 7 — Classes, Inheritance and Virtuality

> [!info] 课程信息
> - **课程：** Stanford CS106L · Fall 2026 · Lecture 7
> - **原讲义：** [2026Fall-07-Classes.pdf](https://web.stanford.edu/class/cs106l/lectures/2026Fall-07-Classes.pdf)，共 **46 页**。
> - **实际范围：** Classes → Inheritance → Virtuality。虽然文件名是 Classes，但后面还讲了抽象类、纯虚函数、菱形继承问题及虚继承。
> - **代码：** 主体按 C++17 整理，`std::numbers::pi` 明确标记为 C++20；以下标注“补充”的解释或示例，是为了消除讲义简化、衔接前几讲和现代 C++ 实践。
> - **学习记录：** 已完成 Counter → BankAccount（含 transferTo）→ SavingsAccount → 虚函数与切片推理 → Shape / Circle / Rectangle → vector<Shape*> 综合练习。本笔记保留你实际写过的代码及错误复盘。

> [!abstract] 一句话理解
> **Class 把数据与行为封装成一种受约束的自定义类型；Inheritance 表示在“is-a”关系下复用并扩展接口；虚函数使基类引用/指针能够在运行期调用实际对象的派生类实现，而虚继承解决多重继承共享基类出现的重复子对象问题。**

前置：[[CS106L_Lecture_02_Types_and_Structs|L2：Types & Structs]] · [[CS106L_Lecture_03_Initialization_and_References|L3：Initialization & References]] · [[CS106L_Lecture_06_Iterators_and_Pointers|L6：Iterators & Pointers]]。
后续：[[CS106L_Lecture_08_Class_Templates_and_Const_Correctness|L8：Class Templates & Const Correctness]]。

---

## 0. PDF 章节地图（页码为 PDF 实际页码）

| 页码 | 讲义内容 | 需要回答的问题 |
|---|---|---|
| 1–6 | 开场、迭代器回顾、课程计划 | 双向迭代器与随机访问迭代器差别？ |
| 7–11 | Why/What/How Classes | 为什么 `struct` 还不够？类究竟是什么？ |
| 12–14 | Access Controls | `public`、`private` 如何构造接口边界？ |
| 15–16 | 1 Class, 2 Files / 2 Members | `.h` 与 `.cpp` 分工；数据成员和成员函数 |
| 17–22 | Elevator 示例、Getter/Setter | 构造器、`this`、接口验证、如何访问私有状态 |
| 23–25 | Constructor, Destructor, Initializer List | 对象初始化/销毁与资源所有权 |
| 26–36 | Inheritance、继承访问方式、`protected` | `class Derived : public Base` 与普通成员访问权限的区别 |
| 37–39 | Virtuality、Abstract Classes、Pure Virtual、override | 什么情况下类不可实例化？为何 `override` 要匹配签名？ |
| 40–43 | Diamond Problem、两种处理方式 | 多重继承为何会产生两份 `Person`？如何虚继承？ |
| 44–46 | Recap / Activity | 从设计约束理解 OOP，而非背语法 |

> [!warning] 讲义中的两个容易误读之处
> 1. 第 20 页 getter 示意写成 `int getCapacity(int capacity);`；正常的读取 getter 不应需要容量作为参数，较合理的是 `int getCapacity() const;`。
> 2. 第 38 页虚函数示例写 `virtual void getCapacity() = 0;`，第 39 页改成 `virtual int getCapacity() = 0;`，两页的签名不一致。派生类 `override` 的参数列表、`const` 限定等必须与基类匹配，返回类型也要满足重写要求。下面采用一套能编译的统一定义。

---

## 1. 为什么需要 class？从 struct 到封装（7–13 页）

### 1.1 自定义数据类型和对象

```cpp
struct StanfordID {
    std::string name;
    std::string sunet;
    int idNumber;
};

StanfordID id{"Preston", "pseay", 100};
```

- `StanfordID` 是**类型**（type）。
- `id` 是该类型的一个**对象 / 实例**（object / instance）。
- `name`、`sunet`、`idNumber` 是**数据成员**（data members / fields）。

但这种公开的 `struct` 允许任意赋值：

```cpp
id.idNumber = -100; // 语法合法，但可能破坏业务规则
```

**问题不在于 C++ 不能保存数据，而是：谁保证数据始终合法？**

### 1.2 封装：隐藏实现，暴露可靠的操作

你在 L5 学习 `std::deque` 时，只调用 `push_back()`、`erase()` 等接口，不需要知道其内部如何组织存储。这就是讲义第 8 页强调的 **Abstraction Boundary（抽象边界）**：

```text
用户代码 ──[公共接口 public]──> 类的内部实现 private
                                    ├── 数据成员
                                    ├── 复杂数据结构
                                    └── 维护不变量的逻辑
```

**封装（Encapsulation）**的重点不仅是“把变量藏起来”，而是把合法操作集中在类内部，对外形成更稳定、可约束的接口。

例如一部电梯不应该让外部随意将容量设为负数，或者允许请求负楼层：

```cpp
class Elevator {
private:
    int floor_;
    int capacity_;

public:
    explicit Elevator(int capacity);
    void request(int floor);
    int getFloor() const;
};
```

### 1.3 `struct` 与 `class` 真正区别是什么？

**两者都能拥有数据成员、成员函数、构造函数、析构函数、继承和虚函数。** C++ 不存在“struct 不能封装”的语言规则。

| 比较 | `struct` | `class` |
|---|---|---|
| 默认成员访问权限 | `public` | `private` |
| 默认继承方式 | `public` | `private` |
| 能否定义成员函数 | 可以 | 可以 |
| 能否有构造/析构函数 | 可以 | 可以 |
| 能否使用继承和 `virtual` | 可以 | 可以 |

常见惯例：简单、数据公开的聚合类型偏向 `struct`；需要维护不变量、隐藏实现的类型偏向 `class`。但这是风格约定，不是严格限制。

### 1.4 成员访问：public / private / protected

```cpp
class Counter {
private:
    int value_ = 0;

public:
    void increment() { ++value_; }
    int value() const { return value_; }
};
```

外部程序：

```cpp
Counter c;
c.increment();       // OK：public
std::cout << c.value(); // OK：public
// c.value_ = -99;     // 编译错误：private
```

- `public`：允许从类外调用的接口。
- `private`：通常只能由此类自己的成员函数及友元访问；派生类也不能直接访问。
- `protected`：自身成员及满足访问条件的派生类成员可以访问，普通外部代码不可直接访问。

**不要机械地给每个字段都写一个无条件 setter**：若任意外部代码仍然可以通过 setter 设置所有值，封装就缺乏对状态的实际约束。

---

## 2. 数据成员、成员函数与 `this`（15–22 页）

### 2.1 两种成员

- **数据成员（member variables / fields）**：每个对象需要保存的状态，例如 `floor_`、`capacity_`。
- **成员函数（member functions / methods）**：对对象执行的操作，例如 `request()`、`getFloor()`。
- 特殊成员函数包括构造函数、析构函数、复制/移动相关函数（后面课程将继续学习）。

### 2.2 `this` 指针解决了什么问题？

来自讲义电梯示例：

```cpp
void Elevator::request(int floor) {
    this->floor_ = floor;
}
```

在非静态成员函数里，`this` 是指向**当前对象**的指针。对它使用 `->`，正好联系 L6 指针：

```cpp
this->floor_  // 相当于当前对象的成员 floor_
```

如果参数和成员同名：

```cpp
class Elevator {
    int floor = 0;
public:
    void request(int floor) {
        this->floor = floor; // 左边是成员；右边是参数
    }
};
```

如果写 `floor = floor;`，两侧名字都解析为参数，不能更新成员。用成员名加后缀 `_` 也是一种常见的消歧策略。

> [!note] 与 L6 的联系
> `ptr->x` 等价于 `(*ptr).x`；`this->floor` 本质上也是通过指向当前对象的指针来访问成员。

---

## 3. 一个类分为 `.h` 和 `.cpp`（15–19 页）

讲义采用 `elevator.h`、`elevator.cpp` 和 `main.cpp` 三个文件说明分工：

```text
项目目录/
├── elevator.h       声明类与公共接口
├── elevator.cpp     定义成员函数的具体逻辑
└── main.cpp         客户端使用代码
```

### 3.1 头文件：类的声明与接口

```cpp
// elevator.h
#pragma once

class Elevator {
private:
    int floor_;
    int capacity_;

public:
    explicit Elevator(int capacity);
    void request(int floor);
    int getFloor() const;
    int getCapacity() const;
};
```

`#pragma once` 广泛用于避免同一翻译单元中头文件被重复包含；标准的跨编译器替代方案是 include guards：`#ifndef ... #define ... #endif`。

### 3.2 源文件：成员函数的定义

```cpp
// elevator.cpp
#include "elevator.h"
#include <stdexcept>

Elevator::Elevator(int capacity)
    : floor_{0}, capacity_{capacity} {
    if (capacity <= 0) {
        throw std::invalid_argument("capacity must be positive");
    }
}

void Elevator::request(int floor) {
    if (floor < 0) {
        throw std::invalid_argument("floor cannot be negative");
    }
    floor_ = floor;
}

int Elevator::getFloor() const {
    return floor_;
}

int Elevator::getCapacity() const {
    return capacity_;
}
```

重点：`Elevator::request` 中的 `::` 是**作用域解析运算符**，告诉编译器这是 `Elevator` 的成员函数，而不是一个无关的全局函数。

### 3.3 客户端与编译

```cpp
// main.cpp
#include "elevator.h"
#include <iostream>

int main() {
    Elevator e{10};
    e.request(3);
    std::cout << e.getFloor() << '\n'; // 3
}
```

在三个文件的目录下：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic \
    main.cpp elevator.cpp -o elevator_app
./elevator_app
```

- 编译阶段会处理每个 `.cpp`（翻译单元），头文件被 `#include` 展开参与编译。
- 链接阶段找到跨文件的函数定义。
- 如果只编译 `main.cpp` 而不链接 `elevator.cpp`，通常出现 **undefined reference**（链接错误）。
- `.h` 不会自动变成一个独立的 `.cpp` 编译单元。

> [!important] 源码能看到不等于有权限访问
> `private` 受 C++ 编译器访问控制；把类声明写在头文件里，并不会使外部代码获得访问其私有成员的权限。所谓封装主要是接口和语言层面的边界，不是信息加密。

---

## 4. 构造函数与析构函数（17–25 页）

### 4.1 Constructor：创建时建立有效状态

```cpp
class Elevator {
    int floor_;
    int capacity_;
public:
    explicit Elevator(int capacity)
        : floor_{0}, capacity_{capacity} {}
};

Elevator e{5};
```

特征：

- 与类名相同 `Elevator(...)`，**不写返回类型**。
- 对象构造时自动调用。
- 可以重载多个构造函数，传入不同参数。
- `explicit` 防止部分意外的隐式类型转换；单参数构造函数常值得加 `explicit`。

### 4.2 初始化列表与构造函数体赋值

讲义在第 24 页给出 initializer list：

```cpp
Elevator::Elevator(int capacity)
    : floor_{0}, capacity_{capacity} {}
```

在冒号之后的部分是**成员初始化列表（member initializer list）**，发生在构造函数体开始运行之前。

对比：

```cpp
// 先进行成员初始化，再在函数体内赋值
Elevator::Elevator(int capacity) {
    floor_ = 0;
    capacity_ = capacity;
}
```

对于 `int`，两种版本都能给成员设置最终值，但初始化列表更直接；对于 `const` 成员、引用成员，**必须在初始化阶段绑定/初始化**，无法先留空再赋值。

```cpp
class Example {
    const int id_;
    int& target_;
public:
    Example(int id, int& target)
        : id_{id}, target_{target} {}
};
```

还需注意：**数据成员按照在类中声明的顺序初始化，而非初始化列表书写顺序**；尤其当一个成员的初始化依赖另一个成员时要格外小心。

### 4.3 Destructor：对象销毁时清理资源

讲义采用动态数组示例：

```cpp
class Elevator {
    int* floors_;
public:
    explicit Elevator(int n)
        : floors_{new int[n]} {}

    ~Elevator() {
        delete[] floors_;
    }
};
```

- 析构函数名以 `~` 开始：`~Elevator()`。
- 无返回类型、不带参数。
- 在对象生命周期结束时自动调用，例如局部对象离开作用域。
- 如果资源由对象独占拥有，析构时应释放对应资源；`new[]` 与 `delete[]` 配对，`new` 与 `delete` 配对。

**重要：上面的示例是为了说明机制，并非推荐直接在日常现代 C++ 中手写 `new[]/delete[]`。** 该类若被默认复制，会复制裸指针，可能发生 double delete。后续课程会学习 Rule of Three/Five/Zero 与 RAII。

### 4.4 现代 C++ 更合适的版本

```cpp
#include <vector>

class Elevator {
    std::vector<int> floors_;
public:
    explicit Elevator(int n)
        : floors_(static_cast<std::size_t>(n)) {}
    // 不需要手写析构函数；vector 会自行释放内存
};
```

这里假设 `n >= 0`，生产代码应当先验证输入，避免把负数转为极大的无符号数。**优先使用资源管理对象，而非裸拥有指针。**

### 4.5 对象生命周期与作用域

```cpp
void f() {
    Elevator e{5}; // 调用构造函数
    // 使用 e
} // e 的析构函数在这里自动被调用
```

C++ 对象具有值语义时，局部对象会在离开作用域时自动清理。把构造和析构视为“进入/离开合法对象状态”的两端，是理解后续 RAII 的基础。

---

## 5. Inheritance：类之间的 “is-a” 关系（27–32 页）

### 5.1 继承的出发点

讲义先用 `Elevator` 及 `IkeaElevator`、`ScaryElevator`、`WaterElevator` 的关系，再用 `Vehicle` 与 `Elevator`、`Car` 等例子说明：

```text
                Vehicle
               /       \
         Elevator       Car
            |
        WaterElevator
```

共同接口可以在基类（base class）中声明，由派生类（derived class）扩展具体行为。

```cpp
class Vehicle {
public:
    void stop() { /* ... */ }
};

class Car : public Vehicle {
public:
    void honk() { /* ... */ }
};

Car car;
car.stop(); // 继承的公共方法
car.honk(); // 新增方法
```

- **基类（base / parent）**：定义共同特性。
- **派生类（derived / child）**：获得基类可继承的成员，并加入自己的数据/行为。
- 使用 `public` 继承通常表达 **is-a**：`Car` 是一种 `Vehicle`。
- 不是所有“使用另一个对象”的关系都应该继承；例如汽车“有一个引擎”（has-a），通常更适合组合（composition）。

### 5.2 `class Square : public Rectangle` 的含义

讲义写：

```cpp
class Rectangle {
    int width;
    int height;
public:
    Rectangle(int w, int h);
    int getArea();
};

class Square : public Rectangle {
public:
    explicit Square(int len);
};

Square::Square(int len) : Rectangle(len, len) {}
```

这说明派生类可以通过**基类构造函数**完成基类部分的初始化。

> [!note] 补充：Rectangle / Square 的设计存在经典 Liskov 替换问题
> 如果 Rectangle 以后有独立的 `setWidth()` 与 `setHeight()`，Square 需要始终保持长宽相等，就可能无法满足基类对行为的承诺。因此“数学上正方形是矩形”不意味着任何实际的软件接口都适合采用 `Square : public Rectangle`。这属于面向对象设计的额外思考。

---

## 6. 两套不同的 access specifiers（31–36 页）

最容易混淆的是：`public/private/protected` 既能写在**类内部成员声明**上，也能写在**继承关系**上。

### 6.1 成员访问权限

```cpp
class Base {
public:
    int a = 1;
protected:
    int b = 2;
private:
    int c = 3;
};
```

- 外部 `x.a` 可以；外部 `x.b` / `x.c` 不可以。
- 派生类成员函数通常能访问 `a`、`b`，但不能直接访问 `c`。

### 6.2 继承方式控制基类接口在派生类中的可见性

```cpp
class D1 : public Base {};
class D2 : protected Base {};
class D3 : private Base {};
```

**注意**：此处 `: public Base` 中的 `public` 是继承访问方式，不是 `Base` 内部声明的 `public:`。

| 基类成员在基类中 | public 继承后在派生类中 | protected 继承后 | private 继承后 |
|---|---|---|---|
| `public` | public | protected | private |
| `protected` | protected | protected | private |
| `private` | 不可直接访问 | 不可直接访问 | 不可直接访问 |

解释：

- `public` 继承：对外通常保留基类 public 接口，最符合 is-a。
- `protected` 继承：原本 public 的基类接口变为派生类的 protected 接口。
- `private` 继承：原本 public/protected 的基类接口对派生类来说是 private；通常不再对外公开 is-a 转换。

**重要：私有继承不是“基类中所有成员都变成能访问的 private”。** 基类原本 private 的成员仍然不能被派生类直接访问。

### 6.3 默认继承权限

```cpp
class Derived : Base {};  // 默认 private 继承
struct Derived2 : Base {}; // 默认 public 继承
```

`class Derived : Base` 往往不是你想要的公开 is-a 关系，写代码时建议明确标出 `public`。

---

## 7. Virtuality：虚函数、运行期多态（37–39 页）

> [!important] 讲义的“Virtuality”实际上包含两种用途不同的 `virtual`
> 1. **虚函数（virtual function）**：控制经由基类接口调用成员函数时的运行期派发（dynamic dispatch）。
> 2. **虚继承（virtual inheritance）**：在菱形继承中共享一个虚基类子对象。下一节单独讲。

### 7.1 没有 virtual 时，调用由静态类型决定

```cpp
#include <iostream>

struct Animal {
    void speak() const { std::cout << "Animal\n"; }
};

struct Dog : Animal {
    void speak() const { std::cout << "Dog\n"; }
};

Dog d;
Animal& a = d;
a.speak(); // Animal；Animal::speak 不是虚函数
```

虽然引用真正绑定的是 `Dog` 对象，但 `Animal::speak()` 不是虚函数，编译时按静态类型 `Animal&` 选定。

### 7.2 virtual + override：真正的运行期多态

```cpp
#include <iostream>

struct Animal {
    virtual ~Animal() = default;
    virtual void speak() const { std::cout << "Animal\n"; }
};

struct Dog : Animal {
    void speak() const override { std::cout << "Dog\n"; }
};

Dog d;
Animal& a = d;
a.speak(); // Dog
```

这里存在两种类型：

- **静态类型（static type）**：变量 `a` 的编译期类型是 `Animal&`。
- **动态类型（dynamic type）**：它引用的实际对象是 `Dog`。

当调用一个**虚函数**时，会根据实际对象的动态类型选择适当的最终重写版本。

`override` 的作用是：要求编译器确认“我真的重写了基类虚函数”，防止不小心创建仅名字相同的新函数。

### 7.3 签名匹配非常重要

下面不能正确重写：

```cpp
struct Base {
    virtual int capacity() const = 0;
};

struct Derived : Base {
    int capacity() override { return 10; } // 错：缺少 const
};
```

修正：

```cpp
struct Derived : Base {
    int capacity() const override { return 10; }
};
```

所以 `const` 不是可以随意加减的语法装饰。它参与成员函数签名的区分，并与 L8 Const Correctness 直接相关。

### 7.4 通过指针/引用进行多态，避免对象切片

```cpp
Dog d;
Animal& ref = d; // 保留实际 Dog 对象
Animal* ptr = &d; // 保留实际 Dog 对象

Animal copy = d;  // 对象切片（object slicing），只复制 Animal 基类部分
```

动态多态一般通过基类**指针或引用**使用。按值复制派生对象到基类对象会发生对象切片；这是 L6 引用/指针的又一次实际用途。

### 7.5 为什么多态基类通常需要虚析构函数？

```cpp
struct Base {
    virtual ~Base() = default;
    virtual void f() = 0;
};
```

如果计划通过 `Base*` 删除 `Derived` 对象，基类通常**必须有 virtual 析构函数**以保证正确销毁整个派生对象。若基类析构函数非虚，直接 `delete basePtr` 在常见情况下是未定义行为。

现代 C++ 优先使用如 `std::unique_ptr<Base>` 的资源管理方案，但它同样需要正确的析构机制。RAII、智能指针会在后续讲到。

---

## 8. Abstract Classes：纯虚函数与抽象类（38–39 页）

### 8.1 纯虚函数与抽象类

```cpp
class Vehicle {
public:
    virtual ~Vehicle() = default;
    virtual int getCapacity() const = 0;
};
```

`= 0` 表示这是一个**纯虚函数（pure virtual function）**。含有尚未被具体实现的纯虚函数的类是**抽象类（abstract class）**，不能直接创建该抽象类对象。

```cpp
// Vehicle v; // 编译错误：抽象类不能实例化
```

抽象类本身仍然可以有普通数据成员、构造函数和已实现的方法；它可以作为派生类对象中的基类子对象存在。

**严格说，纯虚函数不等于“绝对没有函数体”**：纯虚函数可以在类外提供定义（析构函数的情况尤其特殊），但即使提供了定义，`= 0` 仍然使相应接口成为纯虚函数。

### 8.2 派生类完整实现接口

讲义 Vehicle / Bus 的思路，修正签名后：

```cpp
class Vehicle {
protected:
    int seats_;
public:
    explicit Vehicle(int seats) : seats_{seats} {}
    virtual ~Vehicle() = default;
    virtual int getCapacity() const = 0;
};

class Bus final : public Vehicle {
public:
    explicit Bus(int seats) : Vehicle{seats} {}

    int getCapacity() const override {
        return seats_ * 2;
    }
};

Bus b{20};
Vehicle& v = b;
std::cout << v.getCapacity(); // 40
```

讲义第 39 页的 `Bus(int seats) : Vehicle{seats} {}` 正好说明：**派生类构造函数会初始化基类子对象**。

如果 `Bus` 没有实现所要求的纯虚函数，`Bus` 自己仍然是抽象类，不能实例化。

---

## 9. Diamond Problem：菱形继承（40–43 页）

### 9.1 菱形来自哪里？

讲义用 `Person`、`Student`、`Employee`、`TA` 举例：

```text
              Person
             /      \
        Student     Employee
             \      /
                 TA
```

```cpp
#include <string>

struct Person {
    std::string name;
};

struct Student : Person {};
struct Employee : Person {};
struct TA : Student, Employee {};
```

`TA` 经由 `Student` 和 `Employee` **各继承了一份 `Person` 子对象**，故：

```cpp
TA me;
// me.name = "Preston"; // 编译错误：name 有歧义
```

这里不是简单“编译器不知道成员叫什么”，而是 `me` **真的具有两份不同的 `Person::name`**。

### 9.2 解决方式一：明确访问哪条分支

```cpp
me.Student::name = "Preston";
me.Employee::name = "Mr. Seay";
```

这样消除了歧义，但并**没有消除两份 `Person` 子对象**。

### 9.3 解决方式二：虚继承共享基类子对象

```cpp
struct Person {
    std::string name;
};

struct Student : virtual Person {};
struct Employee : virtual Person {};
struct TA : Student, Employee {};

TA me;
me.name = "Preston"; // OK：TA 内部共享唯一的虚基类 Person 子对象
```

这里 `virtual` 位于继承列表中：

```cpp
struct Student : virtual Person {};
```

它表示**虚继承**，不是 `virtual void f()` 那样的虚函数。

### 9.4 两个 virtual 的对比

| 代码 | 含义 | 解决的问题 |
|---|---|---|
| `virtual void f();` | 虚函数 | 基类指针/引用调用哪个实现？ |
| `virtual int f() = 0;` | 纯虚函数 | 派生类需要完成怎样的接口？ |
| `struct B : virtual A {};` | 虚继承 | 多条继承路径能否共享一份 A 子对象？ |

> [!note] 进一步的工程细节
> 在虚继承中，虚基类由**最派生类（most-derived class）**负责初始化；虚继承也可能引入额外实现复杂度。为了避免不必要的耦合，现代 C++ 通常更偏好简单类层次与组合，仅在真正需要共享多重继承的基类子对象时使用虚继承。

---

## 10. 与前六讲最重要的联系

| 之前学到 | 本讲如何继续用到 |
|---|---|
| L2：`struct` 和自定义类型 | `class` 也定义类型，但能建立访问控制与不变量 |
| L3：初始化、`const`、引用 | 构造函数初始化列表；`const` 成员函数；多态基类引用 |
| L4：`std::istream&` 接口抽象 | 类的 public 接口把调用方与实现细节隔开 |
| L5：`vector/map` 容器接口 | `std::deque` 的用户无需知道底层实现：封装的实物例子 |
| L6：指针、`->`、引用 | `this->member`、基类指针/引用、避免对象切片 |
| L6：迭代器不同实现，共同接口 | OOP 类接口与泛型迭代器都体现“抽象”，但依赖机制不同 |

特别注意：OOP 虚函数的运行期多态与后面模板的编译期多态并不相同。两者都允许复用接口，但机制、成本与适用场景不同。

---

## 11. 易错概念速查

| 常见误解 | 正确理解 |
|---|---|
| “`struct` 只能存数据，`class` 才能写函数” | 两者都可以；关键差别是默认访问权限与默认继承方式 |
| “`private` 在 `.h` 里就不私有了” | 权限是编译器检查的语言规则，不取决于文件位置 |
| “constructor 返回对象，所以应该写 `Elevator Elevator(...)`” | 构造函数没有返回类型，名称与类名一致 |
| “在构造函数体中赋值与初始化列表完全一样” | 对 `const`、引用、基类和一些成员类型不等价 |
| “写了 `new[]` 就结束了” | 要匹配 `delete[]`，还需要考虑拷贝、异常与资源所有权 |
| “继承之后就能访问基类 private 字段” | 派生类不能直接访问基类的 private 成员 |
| “`class Child : Base` 是 public 继承” | `class` 默认 private 继承；`struct` 默认 public 继承 |
| “`virtual` 只是让函数能被重写” | 虚函数还决定通过基类接口调用时的动态派发 |
| “`override` 是可以随意省略的装饰” | 非强制，但建议始终写：让编译器检查是否正确重写 |
| “纯虚函数一定完全没有定义” | 可以有类外定义，`=0` 仍使其纯虚 |
| “虚继承和虚函数就是一回事” | 二者是不同语言特性，目的不同 |
| “指定 `Student::name` 就解决了菱形重复” | 只解决访问歧义，不消除两份 `Person` 子对象 |

---

## 12. Coding Lab 总览：从能写 class 到设计可复用接口

> [!success] 本讲实际完成的练习
> | 阶段 | 实现 | 核心知识 |
> |---|---|---|
> | 1 | `Counter` | `.h/.cpp`、`explicit`、初始化列表、`const`、`return *this` |
> | 2 | `BankAccount` | `private`、类不变量、异常、存款与取款验证 |
> | 3 | `transferTo` | `this`、另一对象的引用、同类私有成员访问、操作原子性 |
> | 4 | `SavingsAccount` | `public` 继承、基类构造、复用基类公共接口 |
> | 5 | `annualInterest` | `virtual`、`override`、虚析构、多态 |
> | 6 | 对象切片推理 | 基类引用/指针与基类值副本的差别 |
> | 7 | `Shape / Circle / Rectangle` | 纯虚函数、抽象类、`override`、计算面积 |
> | 8 | `printAreas` | `vector<Shape*>` + 动态派发 + 指针生命周期 |

本节记录**我的真实实现及复盘**，不要求把所有工程规范一次掌握。讨论货币和浮点数时的进阶限制，放在后面的「可选延伸」，不要让它打断当前 C++ 主线。

---

## 13. Exercise 1 — Counter：`this` 与返回自身引用

### 13.1 `Counter.h`：我完成的接口

```cpp
#ifndef COUNTER_H
#define COUNTER_H

class Counter {
private:
    int value_;
    int initial_;

public:
    explicit Counter(int initial = 0);
    int getValue() const;
    Counter& increment();
    Counter& decrement();
    void reset();
};

#endif // COUNTER_H
```

### 13.2 `Counter.cpp`：我完成的实现

```cpp
#include "Counter.h"

Counter::Counter(int initial)
    : value_(initial), initial_(initial) {}

int Counter::getValue() const {
    return value_;
}

Counter& Counter::increment() {
    ++value_;
    return *this;
}

Counter& Counter::decrement() {
    --value_;
    return *this;
}

void Counter::reset() {
    value_ = initial_;
}
```

> [!success] 代码审查结果
> 这一版功能正确，支持 `Counter c{10}` 与 `Counter c;`、链式调用和重置。`explicit` 是一个良好选择，但真正作用是**阻止不希望出现的隐式转换**，而不只是“因为构造函数只有一个参数”。

### 13.3 为什么在类外实现函数时写 `Counter::`？

- 头文件内部：`int getValue() const;` 的作用域已经在 `class Counter { ... }` 里。
- `.cpp` 类外定义：必须用 `int Counter::getValue() const` 告诉编译器**这是 `Counter` 的成员函数定义**；否则成了不同的普通函数，且普通函数不能有末尾的 `const`。
- `::` 是**作用域解析运算符**（scope resolution operator）。
- 类的成员函数中，`value_` 通常可写成 `this->value_`，即当前对象的成员。

### 13.4 `this` 与 Python `self` 的对应关系

```python
class Counter:
    def increment(self):
        self.value += 1
        return self
```

```cpp
Counter& Counter::increment() {
    ++this->value_; // this-> 通常可省略
    return *this;
}
```

| 写法 | 含义 |
|---|---|
| `this` | 指向当前对象的隐式指针；不能把它改成指向别的对象 |
| `*this` | 对 `this` 解引用，得到当前对象的左值 |
| `this->value_` | 当前对象的成员变量 |
| `Counter&` | 返回对当前对象的引用，不复制当前对象 |
| `return *this;` | 支持 `a.increment().increment()` |
| `std::cout << a.getValue()` | `getValue() const` 可以被 `const Counter` 调用 |

> [!warning] `++ref` 与 `++this` 不要混淆
> `int& ref = x; ++ref;` 是给 `x` 加 1，不是让引用改指向下一对象；而 `this` 是不可重新赋值的指针表达式。`this` 不存在于静态成员函数中。

### 13.5 对比 `Counter&` 与 `Counter` 返回值

```cpp
Counter& increment(); // 返回本体引用
Counter  increment(); // 若 return *this，则按值产生对象副本
```

第二种写法仍可能形成合法的链式调用，但后续成员函数可能是在**副本**上执行，不再修改原始对象。这里要联系 Lecture 3 的值语义与引用语义。

### 13.6 `const` 修饰成员函数，不是修饰返回值

```cpp
int getValue() const;  // 约束当前对象在此成员函数中的可修改性
```

`const Counter c{10}; c.getValue();` 合法；`c.increment();` 不合法。`const` 成员函数里的 `this` 可看成 `const Counter* const`（便于理解的表述）。此规则对普通非 `mutable` 成员有效，不能推导为“函数在任何情况下完全没有副作用”。

---

## 14. Exercise 2 — BankAccount：类不变量与构造函数

### 14.1 最终整理版 `BankAccount.h`

```cpp
#ifndef BANKACCOUNT_H
#define BANKACCOUNT_H

class BankAccount {
private:
    double balance_;

public:
    explicit BankAccount(double initialBalance = 0.0);
    virtual ~BankAccount() = default;

    double getBalance() const;
    bool deposit(double amount);
    bool withdraw(double amount);
    bool transferTo(BankAccount& target, double amount);

    virtual double annualInterest() const;
};

#endif // BANKACCOUNT_H
```

> [!bug] 真实错误：Header Guard 后面加分号
> 曾经写成 `#ifndef BANKACCOUNT;` 与 `#define BANKACCOUNT;`。它们是**预处理指令**，不是普通的 C++ 语句，不需要分号；其中第二行可能定义了错误的宏替换。统一写 `#ifndef BANKACCOUNT_H` / `#define BANKACCOUNT_H` / `#endif`。后续 `#pragma once` 也是可用的、被主流编译器支持的替代方式。

### 14.2 `BankAccount.cpp`（学习阶段的简化模型）

```cpp
#include "BankAccount.h"
#include <stdexcept>

BankAccount::BankAccount(double initialBalance)
    : balance_(initialBalance) {
    if (initialBalance < 0.0) {
        throw std::invalid_argument("Negative initial balance");
    }
}

double BankAccount::getBalance() const {
    return balance_;
}

bool BankAccount::deposit(double amount) {
    if (amount <= 0.0) return false;
    balance_ += amount;
    return true;
}

bool BankAccount::withdraw(double amount) {
    if (amount <= 0.0 || amount > balance_) return false;
    balance_ -= amount;
    return true;
}

double BankAccount::annualInterest() const {
    return 0.0;
}
```

核心不变量：在正常有效状态中，希望 `balance_ >= 0`。构造函数拒绝负初始余额，`withdraw` 拒绝透支，`deposit` 拒绝非正金额。

> [!bug] 真实错误：`amount < 0` vs `amount <= 0`
> 题目要求存款/取款金额**严格大于 0**。曾把条件写成 `amount < 0`，因此 `deposit(0)` 返回 `true`，不符合题意。应写 `amount <= 0`，不要遗漏等号。

### 14.3 为什么初始化列表中能先初始化，后抛异常？

```cpp
BankAccount::BankAccount(double initialBalance)
    : balance_(initialBalance) {
    if (initialBalance < 0.0)
        throw std::invalid_argument("negative");
}
```

构造函数体运行前，`balance_` 已初始化；若构造函数抛出异常，整个对象**未完成构造**，调用方得不到一个正常构造完成的 `BankAccount`。这与“允许用户持有负余额账户”完全不同。

---

## 15. Exercise 3 — `transferTo()`：`this`、引用与事务性

### 15.1 我实际写出的版本（普通有限数值情况下可完成练习）

```cpp
bool BankAccount::transferTo(BankAccount& target, double amount) {
    if (amount <= 0.0 || amount > balance_) return false;
    if (!target.deposit(amount)) return false;
    if (!this->withdraw(amount)) return false;
    return true;
}
```

解释 `alice.transferTo(bob, 30)`：

- `this` 指向 `alice`；`balance_` 是 `alice.balance_`。
- `target` 是对 `bob` 的引用；`target.deposit(30)` 修改外部的真实 `bob`，**不是副本**。
- `this->withdraw(30)` 与 `withdraw(30)` 等价。
- `BankAccount& target` 必须是引用（或相应指针），如果按值 `BankAccount target`，修改的将是副本，还可能发生对象切片。

### 15.2 C++ 的 `private` 按类检查，不按对象检查

下面在 `BankAccount` 的成员函数中可以合法写：

```cpp
balance_ -= amount;
target.balance_ += amount;
```

因为 `target` 也是 `BankAccount`，当前成员函数可以访问**同类其他实例**的私有成员。这不代表派生类可以访问基类的 private 成员，二者不要混淆。

### 15.3 为什么「检查两个 bool」仍不等于原子转账？

> [!warning] 设计补充：一次转账需要保证“要么全成功，要么双方都不变”
> 当前流程是 **先存入目标账户，再从源账户取出**。如果将来 `withdraw()` 增加每日额度限制或其他可能失败的规则，那么目标已经存入、源账户却未扣款，直接 `return false` 会留下部分更新的状态。需要在修改前统一校验，或者设计安全的失败回滚机制。仅增加返回值检查，不能自动保证原子性。

本练习是在**单线程、有限金额且当前 `deposit` / `withdraw` 规则不再增加限制**的前提下演示类协作。银行交易中的精确货币表示、溢出、事务与并发问题是工程延伸，不能把该简化代码当作生产级财务实现。

---

## 16. Exercise 4 — SavingsAccount：基类构造 + 继承接口

### 16.1 `SavingsAccount.h`

```cpp
#pragma once
#include "BankAccount.h"

class SavingsAccount : public BankAccount {
private:
    double interestRate_;

public:
    explicit SavingsAccount(double initialBalance = 0.0, double rate = 0.02);
    void applyInterest();
    double annualInterest() const override;
};
```

### 16.2 `SavingsAccount.cpp`

```cpp
#include "SavingsAccount.h"
#include <stdexcept>

SavingsAccount::SavingsAccount(double initialBalance, double rate)
    : BankAccount(initialBalance), interestRate_(rate) {
    if (rate < 0.0) {
        throw std::invalid_argument("Negative interest rate");
    }
}

void SavingsAccount::applyInterest() {
    const double interest = annualInterest();
    if (interest > 0.0) {
        deposit(interest);
    }
}

double SavingsAccount::annualInterest() const {
    return getBalance() * interestRate_;
}
```

最重要的是初始化列表中：

```cpp
: BankAccount(initialBalance), interestRate_(rate)
```

1. 先构造 `BankAccount` 基类子对象（初始化其私有 `balance_`）。
2. 然后初始化派生类自己的 `interestRate_`。
3. 最后执行 `SavingsAccount` 构造函数体，检查利率。

派生类**不能直接访问基类的 private `balance_`**，所以正确使用继承得到的公共接口 `getBalance()` 与 `deposit()`。

### 16.3 `applyInterest()` 与 `annualInterest()` 区别

| 接口 | 是否修改账户 | 功能 |
|---|---|---|
| `double annualInterest() const` | 不修改 | 计算当前余额对应的一次利息数额 |
| `void applyInterest()` | 可能修改 | 将计算出的正利息存入账户 |

```cpp
SavingsAccount s{1000.0, 0.05};
s.annualInterest(); // 50，余额仍为 1000
s.applyInterest();  // 余额变为 1050
s.applyInterest();  // 余额变为 1102.5：复利效果
```

> [!note] 我遇到的零利息情况
> 曾写 `deposit(getBalance() * interestRate_)`。当余额或利率为 0，`deposit(0)` 会返回 false，但余额不变，未导致错误结果；若不想执行一次必然失败的存款，可以先判断 `interest > 0`。

---

## 17. `virtual` / `override` / 虚析构函数：运行期多态

### 17.1 基类提供虚函数接口

```cpp
class BankAccount {
public:
    virtual double annualInterest() const;
    virtual ~BankAccount() = default;
    // ...
};
```

派生类重写同一个签名：

```cpp
class SavingsAccount : public BankAccount {
public:
    double annualInterest() const override;
};
```

- `virtual`：通过基类引用或指针调用时，允许运行期根据真实动态类型选择最终重写的函数。
- `override`：编译器检查此函数确实重写了基类虚函数；派生类中再写一个 `virtual` 并非必要。
- 签名应兼容，尤其 `const` 不能随意丢；`double area() override` **不**等于 `double area() const override`。
- 虚析构函数：若允许 `delete` 一个指向派生对象的基类指针，基类析构函数需要是虚函数，才能正确析构完整对象。

### 17.2 一段代码观察动态派发

```cpp
void printInterest(const BankAccount& account) {
    std::cout << account.annualInterest() << '\n';
}

BankAccount normal{1000};
SavingsAccount savings{1000, 0.05};

printInterest(normal);  // 0
printInterest(savings); // 50
```

`account` 的**静态类型**始终是 `const BankAccount&`，但第二次调用引用的对象动态类型是 `SavingsAccount`，因此选择其 `annualInterest()` 实现。

---

## 18. Object Slicing：为什么使用基类引用/指针，而不是基类值副本？

你在推理题中的答案完全正确：

```cpp
SavingsAccount savings{1000, 0.05};

std::cout << savings.annualInterest() << '\n';  // A: 50

const BankAccount& ref = savings;
std::cout << ref.annualInterest() << '\n';      // B: 50

BankAccount* ptr = &savings;
std::cout << ptr->annualInterest() << '\n';     // C: 50

BankAccount copy = savings;
std::cout << copy.annualInterest() << '\n';    // D: 0
```

| 调用 | 保留原始派生对象？ | 动态派发结果 |
|---|---|---|
| `savings.annualInterest()` | 直接使用派生对象 | 50 |
| `const BankAccount& ref = savings` | 是，引用不创建副本 | 50 |
| `BankAccount* ptr = &savings` | 是，指针指向原对象 | 50 |
| `BankAccount copy = savings` | **否**，构造新基类对象，只复制基类部分 | **0** |

**对象切片（Object Slicing）**：当派生类对象按值复制给基类对象时，新对象只包含基类部分，没有派生类新增的 `interestRate_` 等状态。新对象的实际类型就是 `BankAccount`；`virtual` 不能恢复已经被切掉的派生部分。

> [!tip] 与 L3 的联系
> `const Base&` 是引用绑定；`Base` 是按值构造。语法只差一个 `&`，对象身份和动态类型却有本质差别。

---

## 19. Exercise 5 — Shape：抽象类与纯虚函数

### 19.1 `Shape.h`

```cpp
#pragma once

class Shape {
public:
    virtual double area() const = 0;
    virtual ~Shape() = default;
};
```

`= 0` 不是让 `area()` 返回 `0`，而是声明**纯虚函数**。只要类仍有未被实现的纯虚函数，`Shape` 就是**抽象类**，不能直接 `Shape s;`。

### 19.2 我额外实现了 `Shape::area()`，它居然是合法的

```cpp
// Shape.cpp（可选，不是本题所需）
#include "Shape.h"

double Shape::area() const {
    return 0.0;
}
```

**这段定义合法！** 即使纯虚函数在类外有定义，`Shape` 仍然是抽象类。只有通过显式限定（例如 `circle.Shape::area()`）才会强制调用这个基类实现；普通虚调用仍选择最终重写版本。此练习**无需定义 `Shape::area()`**，所以可省掉 `Shape.cpp`。

> [!warning] 纯虚析构函数是另一个特殊情况
> 如果析构函数被声明为 `virtual ~Base() = 0;`，虽然是纯虚的，仍**必须提供定义**，因为销毁派生类时需要调用基类析构函数。你当前写的是 `= default`，并没有这个问题。

### 19.3 `Circle.h` / `Circle.cpp`

```cpp
// Circle.h
#pragma once
#include "Shape.h"

class Circle : public Shape {
private:
    double radius_;

public:
    explicit Circle(double radius);
    double area() const override;
};
```

```cpp
// Circle.cpp：C++17 版本
#include "Circle.h"
#include <cmath>
#include <stdexcept>

Circle::Circle(double radius) : radius_(radius) {
    if (radius <= 0.0) {
        throw std::invalid_argument("Invalid radius");
    }
}

double Circle::area() const {
    const double pi = std::acos(-1.0);
    return pi * radius_ * radius_;
}
```

> [!bug] 真实编译问题：`std::numbers::pi` 是 C++20
> 原始实现是 `#include <numbers>` + `std::numbers::pi`，**在 C++20 编译通过，但 C++17 不支持**。本笔记统一给出 C++17 的 `std::acos(-1.0)` 写法。若项目使用 `-std=c++20`，原写法也完全正确（C++20 推荐 `std::numbers::pi`）。

### 19.4 `Rectangle.h` / `Rectangle.cpp`

```cpp
// Rectangle.h
#pragma once
#include "Shape.h"

class Rectangle : public Shape {
private:
    double width_;
    double height_;

public:
    Rectangle(double width, double height);
    double area() const override;
};
```

```cpp
// Rectangle.cpp
#include "Rectangle.h"
#include <stdexcept>

Rectangle::Rectangle(double width, double height)
    : width_(width), height_(height) {
    if (width <= 0.0 || height <= 0.0) {
        throw std::invalid_argument("Invalid width or height");
    }
}

double Rectangle::area() const {
    return width_ * height_;
}
```

这里移除了原来 `Rectangle(double,double)` 前面非必要的 `explicit`，不是说原来的写法错误：`explicit` 也可用于多参数构造函数，只是对于当前练习没有强制必要。

### 19.5 为什么 `Shape` 不写显式构造函数，派生类也能构造？

虽然 `Shape` 是抽象类，但仍然能作为 `Circle`、`Rectangle` 的**基类子对象**进行构造。`Shape` 可以拥有隐式生成的默认构造函数，因此派生类构造函数无需像 `SavingsAccount` 那样显式传入基类初始化参数。

---

## 20. Exercise 6 — `vector<Shape*>`：跨讲综合练习

### 20.1 我提交的实现

```cpp
#include <iostream>
#include <vector>
#include "Shape.h"
#include "Circle.h"
#include "Rectangle.h"

void printAreas(const std::vector<Shape*>& shapes) {
    for (const auto& shape : shapes) {
        std::cout << shape->area() << std::endl;
    }
}

int main() {
    Circle c{2.0};
    Rectangle r{3.0, 4.0};

    std::vector<Shape*> shapes{&c, &r};
    printAreas(shapes);
}
```

输出约为：

```text
12.5664
12
```

**本实现正确。** `shapes` 的元素类型是 `Shape*`，调用 `shape->area()` 经由虚函数动态派发给不同派生类。

### 20.2 `const auto&` 到底是什么类型？

对 `std::vector<Shape*>`：

```cpp
for (const auto& shape : shapes)
```

此时 `shape` 的类型是 **`Shape* const&`**——“对一个不可重新赋值的 `Shape*` 指针的引用”；并**不**是 `const Shape*&`，因此不能据此说 `shape` 指向的对象不允许修改。

若这里只读取面积，可以用更清楚的写法：

```cpp
for (const Shape* shape : shapes) {
    std::cout << shape->area() << '\n';
}
```

它让局部指针指向 `const Shape`，且 `area()` 为 `const` 成员函数，正好匹配。

### 20.3 `&c` / `&r` 的所有权和生命周期

`vector<Shape*>` 只保存指针，不负责销毁 `c` 或 `r`。当前 `main()` 中它们在 `printAreas()` 调用时都还活着，因此安全。若保存这些地址的容器比局部对象活得更久，可能出现**悬空指针（Dangling Pointer）**。

未来可学习 `std::unique_ptr<Shape>`，但目前用局部对象 + 不拥有它们的指针已经足以练习多态。

---

## 21. 按概念重新整理：本轮真实错误清单

| 真实情况 | 为什么错或需要注意 | 修正与结论 |
|---|---|---|
| 头文件 `#ifndef BANKACCOUNT;`、`#define BANKACCOUNT;` | 预处理行后多写了分号 | 去分号，使用一致的守卫宏 |
| `deposit()` / `withdraw()` 用 `amount < 0` | 没拒绝 `0` | 使用 `amount <= 0` |
| 以为 `Counter::` 只是让编译通过 | 不理解成员定义的作用域 | `Counter::` 指定**哪个类的成员**正在定义 |
| 怀疑 `this` 是否等同 Python `self` | C++ 中多数成员访问可省略 `this->` | `this` 是隐式指针，`*this` 是当前对象 |
| `transferTo` 先 `deposit` 再 `withdraw` | 检查返回值也不保证两步修改原子性 | 明确简化模型前提；未来统一校验、事务或回滚 |
| 利率为 0 时直接 `deposit(0)` | `deposit(0)` 返回 false，余额保持不变 | 可以跳过非正利息存款 |
| `Circle.cpp` 用 `std::numbers::pi` | 需要 C++20 | C++17 可用 `std::acos(-1.0)` |
| 给 `Shape::area() = 0` 另写定义 | 语法合法，但本题无需此定义 | 纯虚函数依然是纯虚；可删除 `.cpp` |
| 派生类重复写 `virtual`、不写 `override` | 虽可重写，但缺少编译期重写检查 | 首选 `double area() const override` |
| `const auto& shape` 遍历指针 | `const` 保护**指针**，不必然保护所指对象 | `Shape* const&` 与 `const Shape*` 有区别 |
| `Shape*` 指向局部派生对象 | 当前练习合法；若对象销毁后指针保留就危险 | 注意生命周期和所有权，不要从局部函数返回悬空指针 |

---

## 22. 编译组织与完整测试

建议的目录：

```text
lecture7-practice/
├── Counter.h
├── Counter.cpp
├── BankAccount.h
├── BankAccount.cpp
├── SavingsAccount.h
├── SavingsAccount.cpp
├── Shape.h
├── Circle.h
├── Circle.cpp
├── Rectangle.h
├── Rectangle.cpp
└── main.cpp
```

编译（**无需 `Shape.cpp`**，它的纯虚 `area()` 无需定义）：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic \
    Counter.cpp BankAccount.cpp SavingsAccount.cpp \
    Circle.cpp Rectangle.cpp main.cpp \
    -o lecture7_test
./lecture7_test
```

参考 `main.cpp`（复制到上述目录即可运行）：

```cpp
#include "Counter.h"
#include "BankAccount.h"
#include "SavingsAccount.h"
#include "Circle.h"
#include "Rectangle.h"

#include <cassert>
#include <cmath>
#include <iostream>
#include <vector>

void printInterest(const BankAccount& account) {
    std::cout << account.annualInterest() << '\n';
}

void printAreas(const std::vector<Shape*>& shapes) {
    for (const Shape* shape : shapes) {
        std::cout << shape->area() << '\n';
    }
}

int main() {
    Counter c{10};
    c.increment().increment().decrement();
    assert(c.getValue() == 11);
    c.reset();
    assert(c.getValue() == 10);
    const Counter cc{7};
    assert(cc.getValue() == 7);

    BankAccount alice{100};
    BankAccount bob{50};
    assert(alice.transferTo(bob, 30));
    assert(alice.getBalance() == 70);
    assert(bob.getBalance() == 80);
    assert(!alice.transferTo(bob, 1000));

    SavingsAccount savings{1000, 0.05};
    assert(savings.annualInterest() == 50);
    savings.applyInterest();
    assert(savings.getBalance() == 1050);

    const BankAccount& ref = savings;
    assert(ref.annualInterest() == 52.5);
    BankAccount copy = savings;
    assert(copy.annualInterest() == 0);

    Circle circle{2.0};
    Rectangle rectangle{3.0, 4.0};
    std::vector<Shape*> shapes{&circle, &rectangle};
    printAreas(shapes);
    assert(std::abs(circle.area() - 12.566370614359172) < 1e-10);
    assert(rectangle.area() == 12.0);

    std::cout << "All Lecture 7 practice tests passed!\n";
}
```

> [!tip] 测试原则
> 运行成功不代表覆盖所有边界情况。本讲的 `double` 示例主要服务于类与继承的训练；如果进一步追求数值健壮性，需要额外验证 `std::isfinite`、溢出、异常安全、操作原子性等问题。

---

## 23. 核心知识速查（按优先级）

| 主题 | 一句话记忆 | 代表代码 |
|---|---|---|
| 封装 | 公开可靠操作，隐藏内部状态 | `private: double balance_;` |
| 成员定义作用域 | 在类外写函数，需指明所属的类 | `Counter::increment()` |
| 成员初始化列表 | 构造对象时直接初始化成员与基类 | `: BankAccount(initialBalance)` |
| 当前对象 | `this` 是指针，`*this` 是对象 | `return *this;` |
| 只读成员函数 | 尾部 `const` 约束对当前对象的修改 | `double area() const` |
| 继承 | 派生类拥有基类公共接口 | `class Circle : public Shape` |
| 动态派发 | 通过基类引用/指针调用最终重写的虚函数 | `shape->area()` |
| 抽象类 | 纯虚函数 `= 0` 强制具体派生类提供实现 | `virtual double area() const = 0;` |
| 防切片 | 基类按值复制派生对象会丢掉派生部分 | `Base copy = derived;` |
| 虚析构 | 多态基类通常需要虚析构函数 | `virtual ~Shape() = default;` |
| 虚继承 | 解决菱形继承的重复基类子对象 | `class Student : virtual public Person` |

### 五分钟自测

1. `Counter::increment` 中为什么要用 `Counter::`？
2. 为什么 `Counter& increment()` 支持链式调用，而返回 `Counter` 有副本风险？
3. `getValue() const` 的 `const` 修饰了什么？
4. `BankAccount& target` 与 `BankAccount target` 对修改外部对象的影响有何不同？
5. 为什么 `SavingsAccount` 不能直接访问 `balance_`，但 `BankAccount::transferTo` 可以访问 `target.balance_`？
6. 为什么 `SavingsAccount` 构造函数的初始化列表需要写 `BankAccount(initialBalance)`？
7. 对同一对象，通过 `BankAccount&`、`BankAccount*` 调用虚函数为什么仍会执行派生类实现？
8. `BankAccount copy = savings;` 为什么得到 0，而不是 50？
9. `Shape::area() const = 0` 还能定义函数体吗？若定义了 `Shape` 就能实例化了吗？
10. `std::numbers::pi` 要用哪个 C++ 标准？
11. `const auto& shape` 遍历 `vector<Shape*>`，能保证所指的 `Shape` 不可修改吗？
12. `std::vector<Shape*>` 是否自动拥有并释放被指向的对象？

> [!example]- 自测参考答案
> 1. `::` 指明正在定义的是类的成员函数，不是全局函数。
> 2. `return *this` 返回当前对象的引用；按值返回会创建副本，后续链式调用可能修改副本。
> 3. 约束当前对象的普通状态不能通过该函数修改，也影响可调用的成员函数。
> 4. 引用修改真实 target；按值只修改副本。
> 5. 派生类不能直接访问基类 private；同一个类的成员函数可以访问同类任意对象的 private。
> 6. 因为基类构造需要 initialBalance 参数；基类部分必须先构造。
> 7. 虚函数通过实际对象的动态类型确定最终重写版本。
> 8. 按值复制生成新基类对象，发生切片。
> 9. 可以在类外提供定义；即使提供，仍是纯虚函数，`Shape` 仍抽象。
> 10. `std::numbers::pi` 属于 C++20。
> 11. 不能。该 `const auto&` 是 `Shape* const&`。
> 12. 不拥有；仅保存地址，须保证对象活到所有使用结束。

---

## 24. 下一讲：Class Templates & Const Correctness

Lecture 8 将在本讲基础上深入：

- 为什么 `int getValue() const` 是一种接口承诺，而非返回值修饰？
- 如何让自定义类适用于多种成员类型：`template <typename T>`？
- 哪些场景中 `const T&`、`T* const` 与 `const T*` 不同？

> [!summary] 本讲最核心的三个变化
> 1. **从使用现成类型 → 能设计带约束的自定义类型**：`Counter`、`BankAccount`。
> 2. **从独立类型 → 能基于一个接口设计新类型**：`SavingsAccount`、`Shape` 派生类。
> 3. **从对象直接调用 → 通过统一基类接口进行动态派发**：`vector<Shape*>` 中调用 `area()`，无需判断具体形状。
