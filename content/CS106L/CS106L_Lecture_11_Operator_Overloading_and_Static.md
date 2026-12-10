---
title: "CS106L Lecture 11 — Operator Overloading and Static"
course: "Stanford CS106L"
lecture: 11
tags: [C++, CS106L, Operator-Overloading, Static, Object-Lifecycle]
status: completed
---

# CS106L Lecture 11 — Operator Overloading and Static

> [!info] 课程信息
> - Stanford CS106L，Lecture 11
> - 原始讲义：[2026 Fall Lecture 11 PDF](https://web.stanford.edu/class/cs106l/lectures/2026Fall-11-OperatorOverloadingAndStatic.pdf)
> - 主题：运算符重载、成员与非成员运算符、`friend`、静态成员变量和静态成员函数。
> - 实践：Hero 类综合练习。

## 1. 本讲知识地图

| 部分 | 核心内容 |
|---|---|
| Motivation | 为什么自定义类型需要运算符重载 |
| What can we overload? | 可重载与不可重载的运算符 |
| Member vs. Non-member | 成员与非成员运算符 |
| `friend` | 友元函数与私有成员访问 |
| `static` | 静态成员变量、静态成员函数及其他用法 |
| 综合练习 | Hero 类、对象计数与生命周期 |

---

# Part I — Operator Overloading

## 2. 为什么需要运算符重载？

### 2.1 从 Lambda 和 Functor 回顾

Lecture 10 学过，Lambda 可以理解为编译器生成的、重载了函数调用运算符 `operator()` 的对象。

```cpp
auto isStrong = [](int power) {
    return power > 80;
};
```

概念上类似：

```cpp
class IsStrong {
public:
    bool operator()(int power) const {
        return power > 80;
    }
};
```

因此：

```cpp
isStrong(90);
```

本质上是调用对象的 `operator()`。

### 2.2 Hero 为什么需要比较运算符？

假设：

```cpp
Hero captain{"Captain Const", 70};
Hero lass{"Lambda Lass", 90};

Hero weaker = std::min(captain, lass);
```

`std::min` 的核心比较逻辑可以简化为：

```cpp
template <typename T>
const T& min(const T& a, const T& b) {
    return (b < a) ? b : a;
}
```

对于 `int`，编译器知道 `<` 的含义；但对于自定义的 `Hero`，编译器不知道应该按照名字、战斗力还是其他属性比较。

如果我们规定“战斗力低的 Hero 更小”，就可以重载 `<`：

```cpp
bool operator<(const Hero& other) const {
    return power_ < other.power_;
}
```

这样 `std::min`、`std::sort` 等通用算法就能够使用这个类型。

**运算符重载的核心价值：让自定义类型能够以符合直觉的方式参与 C++ 表达式和泛型算法。**

### 2.3 运算符设计原则

> [!important] Principle of Least Astonishment
> 运算符应当表达读者通常预期的含义。
> - `a + b` 应当表达合理的加法或组合语义。
> - 不要让 `operator+` 执行与加法无关的操作。
> - 如果一个操作的含义不直观，优先使用有明确名字的普通函数。

## 3. 哪些运算符可以重载？

### 3.1 常见可重载运算符

| 类别 | 运算符 |
|---|---|
| 算术 | `+`、`-`、`*`、`/`、`%` |
| 位运算 | `^`、`&`、`\|`、`~`、`<<`、`>>` |
| 比较 | `<`、`>`、`==`、`!=`、`<=`、`>=`、`<=>` |
| 赋值 | `=`、`+=`、`-=`、`*=`、`/=` 等 |
| 自增/自减 | `++`、`--` |
| 逻辑 | `&&`、`\|\|`、`!` |
| 其他 | `,`、`->`、`->*`、`()`、`[]` |
| 内存管理 | `new`、`new[]`、`delete`、`delete[]` |

`operator()` 是 Functor 和 Lambda 的基础。

### 3.2 不能重载的运算符

讲义列出的不可重载项目包括：

- `::`：作用域解析
- `?:`：三元条件运算符
- `.`：成员访问
- `.*`：指向成员的指针访问
- `sizeof`
- `typeid`
- 类型转换语法

这些操作与语言的名称、类型和语法结构紧密相关，不能由用户改变其含义。

### 3.3 运算符重载的基本限制

- 不能创造新的运算符，例如 `operator**`。
- 不能改变已有运算符的优先级和结合性。
- 不能改变运算符原有的操作数数量。
- 至少有一个操作数必须是用户定义类型或枚举类型，不能重载 `int + int`。

另外，重载 `&&` 和 `||` 不保留内置版本的短路求值行为，设计时需要特别谨慎。

## 4. 基本语法

```cpp
return_type operator<symbol>(parameter_list);
```

例如：

```cpp
bool operator<(const Hero& other) const;
```

其中：
- `bool`：返回类型。
- `operator<`：重载小于运算符。
- `const Hero& other`：显式参数。
- 末尾的 `const`：限制当前对象不能被该成员函数修改。

---

## 5. Member Operator Overloading

### 5.1 成员运算符的写法

```cpp
class Hero {
private:
    std::string name_;
    int power_;

public:
    bool operator<(const Hero& other) const {
        return power_ < other.power_;
    }
};
```

调用：

```cpp
captain < lass;
```

等价于：

```cpp
captain.operator<(lass);
```

对于成员二元运算符：
- 左操作数是当前对象，即隐式的 `*this`。
- 右操作数是显式参数。

因此普通二元成员运算符只需要一个显式参数。

### 5.2 为什么可以访问 `other.power_`？

同一个类的成员函数可以访问该类任意对象的私有成员，而不局限于当前对象。

所以：

```cpp
return power_ < other.power_;
```

合法。

其中 `power_` 等价于 `this->power_`。

### 5.3 为什么比较函数要有两个 const？

```cpp
bool operator<(const Hero& other) const;
```

第一个 `const`：

```cpp
const Hero& other
```

不允许通过 `other` 修改右操作数。

第二个 `const`：

```cpp
... const
```

表示该成员函数不能通过隐式 `this` 修改当前对象的普通非 `mutable` 成员。

比较操作通常不应改变对象，因此这种声明符合语义。

---

## 6. Member vs. Non-member Operator Overloading

### 6.1 两种形式

**成员运算符：**

```cpp
bool Hero::operator<(const Hero& rhs) const {
    return power_ < rhs.power_;
}
```

表达式：

```cpp
a < b;
```

解释为：

```cpp
a.operator<(b);
```

**非成员运算符：**

```cpp
bool operator<(const Hero& lhs, const Hero& rhs) {
    return lhs.power() < rhs.power();
}
```

表达式：

```cpp
a < b;
```

解释为：

```cpp
operator<(a, b);
```

### 6.2 对比

| 特征 | Member | Non-member |
|---|---|---|
| 定义形式 | 类的成员函数 | 类外普通函数 |
| 左操作数 | 隐式当前对象 `this` | 显式参数 `lhs` |
| 右操作数 | 显式参数 | 显式参数 `rhs` |
| 默认能否访问 private | 可以 | 不可以 |
| 能否声明为 `friend` | 不需要 | 可以 |

### 6.3 为什么需要 Non-member？

**场景一：左操作数不是自己的类。**

```cpp
Hero buffed = 2 * captain;
```

如果 `operator*` 是 `Hero` 的成员函数，那么 `captain * 2` 可以调用 `captain.operator*(2)`，但 `2 * captain` 不能调用 `int` 的成员函数。

可以定义：

```cpp
Hero operator*(int factor, const Hero& hero);
```

**场景二：需要与不属于自己的类进行运算。**

```cpp
std::cout << captain;
```

左操作数是 `std::ostream`。我们不能通过修改标准库的 `std::ostream` 类来为 `Hero` 添加成员函数，因此 `operator<<` 通常采用非成员形式。

**场景三：希望两个操作数以对称方式参与运算。**

例如 `a + b`，非成员函数可以将两边都作为显式参数处理。

> [!warning] 避免冲突
> 不要同时提供相互冲突的成员与非成员 `<` 重载。若两者都能匹配同一个表达式，可能造成重载歧义。

### 6.4 如何选择？

- 运算符天然作用于当前对象，例如 `operator=`、`operator[]`、`operator()`，通常使用成员函数。
- 左操作数可能不是自己的类型，通常考虑非成员函数。
- 两个操作数需要对称处理时，通常考虑非成员函数。
- 是否需要访问 private，再决定是否使用 `friend`。

---

## 7. friend：友元函数

### 7.1 为什么需要 friend？

假设定义：

```cpp
Hero operator+(const Hero& lhs, const Hero& rhs) {
    return Hero{
        lhs.name_ + " & " + rhs.name_,
        lhs.power_ + rhs.power_
    };
}
```

这是非成员函数，但它直接访问 `lhs.name_`、`lhs.power_` 等私有成员，因此普通非成员函数没有权限这样做。

### 7.2 friend 的声明

在类内声明：

```cpp
class Hero {
private:
    std::string name_;
    int power_;

public:
    friend Hero operator+(
        const Hero& lhs,
        const Hero& rhs
    );
};
```

然后在类外定义：

```cpp
Hero operator+(const Hero& lhs, const Hero& rhs) {
    return Hero{
        lhs.name_ + " & " + rhs.name_,
        lhs.power_ + rhs.power_
    };
}
```

### 7.3 friend 的本质

`friend` 允许指定的非成员函数或类访问当前类的 private 和 protected 成员。

但它不会让非成员函数变成成员函数：

- `friend` 函数仍然是普通非成员函数。
- 它没有隐式 `this` 指针。
- 它通过显式参数接收对象。
- 它获得被授予的访问权限。

### 7.4 什么时候不需要 friend？

如果类提供了足够的公共接口：

```cpp
const std::string& name() const;
int power() const;
```

那么非成员函数可以这样写：

```cpp
Hero operator+(const Hero& lhs, const Hero& rhs) {
    return Hero{
        lhs.name() + " & " + rhs.name(),
        lhs.power() + rhs.power()
    };
}
```

不需要 `friend`。优先考虑公共接口是否已经足够，不要为了方便滥用友元。

---

## 8. 经典案例：重载 operator<<

希望支持：

```cpp
std::cout << captain;
```

输出：

```text
Captain Const (power 70)
```

### 8.1 类内声明

```cpp
class Hero {
private:
    std::string name_;
    int power_;

public:
    friend std::ostream& operator<<(
        std::ostream& out,
        const Hero& hero
    );
};
```

### 8.2 类外定义

```cpp
std::ostream& operator<<(
    std::ostream& out,
    const Hero& hero
) {
    out << hero.name_
        << " (power " << hero.power_ << ")";

    return out;
}
```

### 8.3 为什么是非成员函数？

`std::cout << captain` 的左操作数是 `std::ostream`，不是 `Hero`。因此通常定义非成员函数：

```cpp
operator<<(std::ostream&, const Hero&);
```

### 8.4 为什么返回 `std::ostream&`？

为了支持链式输出：

```cpp
std::cout << captain
          << " teams up with "
          << lass << '\n';
```

每次 `operator<<` 都返回同一个输出流的引用，后续操作才能继续。

不能返回 `std::ostream` 对象的值，因为流对象不可复制。

### 8.5 不要在 operator<< 内部擅自换行

推荐：

```cpp
std::ostream& operator<<(
    std::ostream& out,
    const Hero& hero
) {
    out << hero.name_ << " (power " << hero.power_ << ")";
    return out;
}
```

由调用者决定是否换行：

```cpp
std::cout << captain << '\n';
```

不要在运算符内部固定使用 `std::endl`，否则会给链式输出带来不必要的换行和刷新。

## 9. 运算符设计原则

讲义强调：
1. 运算符应该具有符合预期的含义。
2. 不要让 `operator+` 执行与加法无关的操作。
3. 如果操作含义不明显，使用命名函数。
4. 只重载真正需要的运算符。

可以根据已有的相等比较定义不等比较：

```cpp
bool operator!=(const Hero& lhs, const Hero& rhs) {
    return !(lhs == rhs);
}
```

---

# Part II — Static

## 10. 为什么需要 static 成员变量？

假设希望统计 Hero 的数量。

最初可能写成：

```cpp
class Hero {
private:
    int heroCount = 0;

public:
    Hero() {
        ++heroCount;
    }
};
```

但这个设计不正确：每个 Hero 对象都有自己独立的 `heroCount`，不能统计整个类创建的对象。

我们需要一个所有 Hero 对象共享的变量。

## 11. Static Member Variables

### 11.1 传统写法

```cpp
class Hero {
private:
    std::string name_;
    int power_;

    static int heroCount_;
};
```

在类外定义一次：

```cpp
int Hero::heroCount_ = 0;
```

构造函数中增加：

```cpp
Hero::Hero(std::string name, int power)
    : name_(std::move(name)), power_(power) {
    ++heroCount_;
}
```

### 11.2 static 成员变量的含义

- 它属于整个类，而不是某个具体对象。
- 所有对象共享同一份静态成员变量。
- 它不作为每个对象的普通数据成员重复存储。
- 传统写法需要在类外提供一次定义。

### 11.3 C++17 的 inline static

C++17 可以直接在类内定义：

```cpp
class Hero {
private:
    inline static int heroCount_ = 0;
};
```

这样不需要再在 `.cpp` 文件中单独定义。

> [!important] 声明与定义
> 传统写法：
>
> ```cpp
> class Hero {
>     static int heroCount_;
> };
> int Hero::heroCount_ = 0;
> ```
>
> C++17：
>
> ```cpp
> inline static int heroCount_ = 0;
> ```

---

## 12. Static Member Functions

### 12.1 基本写法

```cpp
class Hero {
private:
    inline static int heroCount_ = 0;

public:
    static int getHeroCount();
};
```

类外定义：

```cpp
int Hero::getHeroCount() {
    return heroCount_;
}
```

注意：`static` 写在类内声明中，类外定义时不再写 `static`。

### 12.2 如何调用？

```cpp
std::cout << Hero::getHeroCount();

Hero captain{"Captain Const", 70};
Hero lass{"Lambda Lass", 90};

std::cout << Hero::getHeroCount();
```

可以通过类名直接调用：

```cpp
Hero::getHeroCount();
```

因为它属于类，不需要某个具体对象。

### 12.3 静态成员函数没有 this

普通成员函数：

```cpp
int getPower() const {
    return power_;
}
```

隐式接收当前对象，可以理解为通过 `this` 访问 `power_`。

静态成员函数：

```cpp
static int getHeroCount() {
    return heroCount_;
}
```

没有隐式 `this`。因此不能直接访问某个对象的非静态成员：

```cpp
static int getPower() {
    return power_;  // 错误：不知道是哪一个 Hero 的 power_
}
```

### 12.4 静态成员函数仍然有 private 访问权限

静态成员函数虽然没有 `this`，但仍然是类的成员函数，因此拥有访问该类私有成员的权限。

如果显式传入一个对象，就可以访问其私有成员：

```cpp
static int getPowerOf(const Hero& hero) {
    return hero.power_;
}
```

“有没有 `this`”和“有没有 private 访问权限”是两个不同的问题。

### 12.5 静态成员函数不能有成员函数末尾的 const

普通成员函数可以写：

```cpp
int getPower() const;
```

静态成员函数不能写：

```cpp
static int getHeroCount() const;  // 不合法
```

因为成员函数末尾的 `const` 是对隐式当前对象的限制，而静态成员函数没有这样的对象。

---

## 13. static 的三种常见用法

### 13.1 类中：类级别共享成员

```cpp
class Hero {
    inline static int heroCount_ = 0;
};
```

所有 Hero 对象共享同一个变量。

### 13.2 函数中：跨调用保留状态

```cpp
int rescueCount() {
    static int count = 0;
    return ++count;
}
```

调用：

```cpp
rescueCount();  // 1
rescueCount();  // 2
rescueCount();  // 3
```

局部静态变量：
- 只初始化一次。
- 在函数多次调用之间保留状态。
- 名字仍然遵守局部作用域规则，不能在函数外直接访问。

### 13.3 文件作用域：限制链接可见性

```cpp
static void secretLair() {
    // ...
}
```

在文件作用域定义的 `static` 函数具有内部链接，只能在当前翻译单元中通过普通名字查找使用。

现代 C++ 也常用匿名命名空间表达文件内部实现：

```cpp
namespace {

void secretLair() {
    // ...
}

}
```

### 13.4 三种 static 对比

| 位置 | 主要含义 |
|---|---|
| 类内静态成员变量 | 所有对象共享 |
| 函数内局部静态变量 | 跨函数调用保留状态 |
| 文件作用域 static | 内部链接，限制其他翻译单元访问 |

同一个关键字在不同位置具有不同的语言语义，不能混为一谈。

---

# Part III — Hero 综合编程练习

## 14. 练习目标

将本讲内容整合到 Hero 类中：

1. 成员 `operator<`：比较战斗力。
2. 非成员 `operator+`：组合两个 Hero。
3. `friend operator<<`：支持流输出。
4. `inline static`：共享对象计数器。
5. Copy Constructor：复制构造时更新计数器。
6. Destructor：对象销毁时更新计数器。
7. Copy Assignment：赋值时不增加对象计数。

## 15. 完整 Hero 类

```cpp
#include <iostream>
#include <string>
#include <utility>

class Hero {
private:
    std::string name_;
    int power_;

    inline static int count_ = 0;

public:
    // 普通构造函数
    Hero(std::string name, int power)
        : name_(std::move(name)), power_(power) {
        ++count_;
    }

    // Copy Constructor
    Hero(const Hero& other)
        : name_(other.name_), power_(other.power_) {
        ++count_;
    }

    // Copy Assignment Operator
    Hero& operator=(const Hero& other) {
        if (this != &other) {
            name_ = other.name_;
            power_ = other.power_;
        }
        return *this;
    }

    // Destructor
    ~Hero() {
        --count_;
    }

    const std::string& name() const {
        return name_;
    }

    int power() const {
        return power_;
    }

    // Member operator
    bool operator<(const Hero& other) const {
        return power_ < other.power_;
    }

    // Non-member friend operators
    friend Hero operator+(
        const Hero& hero1,
        const Hero& hero2
    );

    friend std::ostream& operator<<(
        std::ostream& out,
        const Hero& hero
    );

    // Static member function
    static int getHeroCount() {
        return count_;
    }
};
```

类外定义：

```cpp
Hero operator+(const Hero& hero1, const Hero& hero2) {
    return Hero{
        hero1.name_ + " & " + hero2.name_,
        hero1.power_ + hero2.power_
    };
}

std::ostream& operator<<(
    std::ostream& out,
    const Hero& hero
) {
    out << hero.name_ << " (power " << hero.power_ << ")";
    return out;
}
```

## 16. 三种对象操作：构造、复制构造、赋值

### 16.1 普通构造

```cpp
Hero captain{"Captain", 70};
```

创建一个新对象，计数器增加。

### 16.2 复制构造

```cpp
Hero copy = captain;
```

创建一个新对象，并用已有对象初始化它。

调用：

```cpp
Hero(const Hero& other);
```

计数器增加。

注意：虽然语法里有 `=`，但这是构造，不是赋值，因为 `copy` 在此之前尚不存在。

### 16.3 复制赋值

```cpp
Hero target{"Target", 30};
target = captain;
```

`target` 已经存在，只是修改它的内部状态。

调用：

```cpp
Hero& operator=(const Hero& other);
```

计数器不变。

### 16.4 对照表

| 操作 | 调用机制 | 是否创建对象 | count 变化 |
|---|---|---:|---:|
| `Hero a{"A", 10}` | 普通构造函数 | 是 | +1 |
| `Hero b = a` | Copy Constructor | 是 | +1 |
| `Hero b{a}` | Copy Constructor | 是 | +1 |
| `b = a` | Copy Assignment | 否 | 0 |
| 对象离开作用域 | Destructor | 销毁对象 | -1 |

> [!warning] 不要只看等号判断是否赋值
> `Hero b = a;` 是复制构造，因为 `b` 尚不存在。
>
> `b = a;` 是复制赋值，因为 `b` 已经存在。

## 17. 为什么 operator= 不能增加计数器？

错误实现：

```cpp
void operator=(const Hero& other) {
    *this = other;
    ++count_;
}
```

这里有两个问题：

1. `*this = other` 会再次调用同一个 `operator=`，导致无限递归。
2. 赋值没有创建新对象，因此不应该增加对象计数器。

正确实现：

```cpp
Hero& operator=(const Hero& other) {
    if (this != &other) {
        name_ = other.name_;
        power_ = other.power_;
    }
    return *this;
}
```

其中：
- `this != &other` 用于处理自我赋值。
- 直接复制每个数据成员。
- 返回 `*this` 的引用，支持链式赋值。
- 不修改 `count_`。

## 18. C++17 Guaranteed Copy Elision

考虑：

```cpp
Hero operator+(const Hero& hero1, const Hero& hero2) {
    return Hero{
        hero1.name_ + " & " + hero2.name_,
        hero1.power_ + hero2.power_
    };
}
```

调用：

```cpp
Hero team = captain + lass;
```

在 C++17 中，`operator+` 返回的同类型纯右值可以直接构造 `team`，不会额外调用 Copy Constructor。

计数器只增加一次。

这叫作 **Guaranteed Copy Elision（保证复制消除）**。

它与编译器可选择执行的传统复制消除不同：对于符合条件的 C++17 纯右值初始化，复制或移动构造并不是必须先发生再被优化掉，而是对象直接在目标位置构造。

## 19. 完整对象生命周期测试

```cpp
int main() {
    assert(Hero::getHeroCount() == 0);

    {
        Hero captain{"Captain", 70};
        Hero lass{"Lass", 90};

        assert(Hero::getHeroCount() == 2);

        // Copy Constructor
        Hero copy = captain;
        assert(Hero::getHeroCount() == 3);

        // 创建新对象
        Hero target{"Target", 30};
        assert(Hero::getHeroCount() == 4);

        // Copy Assignment
        target = lass;

        // 赋值不创建新对象
        assert(Hero::getHeroCount() == 4);

        // operator+，C++17 保证复制消除
        Hero team = captain + lass;
        assert(Hero::getHeroCount() == 5);
    }

    // 所有对象离开作用域并被析构
    assert(Hero::getHeroCount() == 0);

    std::cout << "All tests passed!\n";
}
```

### 19.1 计数器变化

| 步骤 | 操作 | 对象数量 |
|---|---|---:|
| 初始 | 无对象 | 0 |
| 1 | 创建 captain、lass | 2 |
| 2 | 复制 copy | 3 |
| 3 | 创建 target | 4 |
| 4 | `target = lass` | 4 |
| 5 | 创建 team | 5 |
| 6 | 离开作用域 | 0 |

> [!note] 计数器语义的区别
> **讲义原始目标**是统计“曾经创建过多少个 Hero”。对于这种累计计数，构造时增加，析构时不减少。
>
> **本次扩展练习**统计的是“当前存活的 Hero 对象数量”。因此构造和复制构造时增加，析构时减少。
>
> 两者是不同的统计目标，不要混淆。

---

# Part IV — 易混淆概念与复习

## 20. Member、Non-member、friend 与 static member function

| 概念 | 是不是类成员 | 有没有隐式 this | 默认能否访问 private |
|---|---|---|---|
| 普通成员函数 | 是 | 有 | 可以 |
| 静态成员函数 | 是 | 没有 | 可以，但访问非静态成员需要显式对象 |
| 普通非成员函数 | 否 | 没有 | 不可以 |
| friend 非成员函数 | 否 | 没有 | 可以 |

## 21. Static 和普通成员的区别

| 比较 | 普通成员 | Static 成员 |
|---|---|---|
| 所属对象 | 每个对象独立拥有 | 整个类共享 |
| 普通成员函数是否有 this | 有 | 静态成员函数没有 |
| 能否直接访问非静态成员 | 可以 | 不可以 |
| 能否通过类名调用 | 非静态成员函数不能直接这样调用 | 可以 |

## 22. Copy Constructor 和 Copy Assignment

| 比较 | Copy Constructor | Copy Assignment |
|---|---|---|
| 典型形式 | `Hero b = a;` | `b = a;` |
| 对象是否已存在 | 否 | 是 |
| 作用 | 初始化新对象 | 修改已有对象 |
| 是否创建对象 | 是 | 否 |
| 本练习中是否增加 count | 是 | 否 |

## 23. 本讲最重要的六个结论

1. 运算符重载让自定义类型能够自然参与表达式和 STL 算法。
2. 成员运算符的左操作数是当前对象；非成员运算符的两个操作数都是显式参数。
3. 非成员运算符可以通过 `friend` 获得私有成员访问权限，但仍然不是类成员函数。
4. `operator<<` 返回 `std::ostream&`，以支持链式输出。
5. 静态成员变量属于整个类，静态成员函数没有隐式 `this`。
6. 复制构造会创建新对象；复制赋值只修改已有对象。

## 24. 自测题

1. 为什么 `std::min(captain, lass)` 最初不能编译？
2. 成员与非成员 `operator<` 的参数和调用方式有什么区别？
3. 为什么 `operator<<` 通常使用非成员函数？
4. `friend` 函数是不是类成员函数？它有没有 `this`？
5. 静态成员函数为什么不能直接访问 `power_`？
6. `Hero b = a;` 和 `b = a;` 分别调用什么？哪一种会增加对象计数？
7. 为什么 `Hero team = captain + lass;` 在 C++17 中不会额外调用 Copy Constructor？
8. 如果统计当前存活对象数量，为什么析构函数需要减少计数器？如果统计历史创建总数呢？

<details>
<summary>自测题参考答案</summary>

1. `std::min` 默认需要 `<` 比较两个对象，最初 Hero 没有定义这个操作。
2. 成员运算符的左操作数是隐式 `this`，右操作数是显式参数；非成员运算符的两个操作数都是显式参数。
3. 因为 `std::cout << captain` 的左操作数是 `std::ostream`，不能通过修改标准库类来添加 Hero 成员函数。
4. 不是。friend 函数仍然是非成员函数，没有隐式 `this`，但拥有被授予的私有成员访问权限。
5. 静态成员函数没有隐式 `this`，不知道要访问哪个对象的 `power_`。若显式传入 Hero 对象，则可以访问其私有成员。
6. `Hero b = a;` 是复制构造；`b = a;` 是复制赋值。只有复制构造创建新对象并增加计数。
7. C++17 对符合条件的纯右值初始化保证复制消除，返回对象直接构造在目标位置。
8. 存活数量需要在对象销毁时减少；历史创建总数是累计值，析构时不减少。

</details>

## 25. 复习清单

- [x] 能解释为什么自定义类型需要运算符重载。
- [x] 能实现成员 `operator<`。
- [x] 能区分成员与非成员运算符。
- [x] 能解释 `friend` 的访问权限。
- [x] 能实现非成员 `operator+`。
- [x] 能实现 `operator<<` 并支持链式输出。
- [x] 能解释 `inline static`。
- [x] 能实现静态成员函数。
- [x] 能区分 Copy Constructor 和 Copy Assignment。
- [x] 能解释析构函数与对象计数器的关系。
- [x] 能解释 C++17 Guaranteed Copy Elision。

## 26. 后续学习建议

进入下一讲之前，建议能够不看笔记独立完成：

1. 写一个支持 `operator<` 的自定义类，并让它可以用于 `std::sort`。
2. 写一个非成员 `operator+`，并通过 `friend` 访问私有成员。
3. 为自定义类型实现 `operator<<`，支持连续输出。
4. 实现类级别的 `inline static` 计数器。
5. 用测试程序验证构造、复制构造、赋值和析构的区别。

> [!success] Lecture 11 完成
> 本讲 Hero 综合练习已经通过对象生命周期测试。
>
> 下一步：进入 CS106L Lecture 12，继续学习 C++ 的核心语言特性。
