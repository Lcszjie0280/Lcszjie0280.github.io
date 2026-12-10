---
title: "CS106L Lecture 15 — Optional & Type Safety"
aliases:
  - "CS106L L15 类型安全与 Optional"
course: Stanford CS106L
term: Fall 2026
lecture: 15
status: completed
language: zh-CN
tags:
  - cpp
  - cs106l
  - c++17
  - type-safety
  - optional
  - enum-class
  - obsidian-notes
source: "https://web.stanford.edu/class/cs106l/lectures/2026Fall-15-Optional%26TypeSafety.pdf"
---

# CS106L Lecture 15 — Optional & Type Safety

> [!info] 课程来源与学习状态
> - **原始 Slides**：[Stanford CS106L Fall 2026 — Optional & Type Safety](https://web.stanford.edu/class/cs106l/lectures/2026Fall-15-Optional%26TypeSafety.pdf)，共 **52 页**。
> - **讲义主线**：Type Safety → `std::optional` → Enums → Recap。
> - **先修联系**：[[CS106L_Lecture_13_Move_Semantics|Lecture 13 — Move Semantics]]、Lecture 10 的 Lambda / STL 算法、Lecture 11 的运算符重载。
> - **本轮实践**：Safe Search、TrafficLight Parser、TrafficLight State Machine；三道核心练习均已完成。
> - 下面明确区分 **Slides 原有内容** 与 **实践复盘 / 延伸补充**，以便复习时不混淆。

## 0. 本讲路线图

| 讲义位置（PDF 页码，约） | 原始主题 | 要回答的问题 |
|---|---|---|
| 1–3 | 回顾与 Agenda | 上一讲资源转移和本讲类型安全有什么不同？ |
| 4–11 | **Type Safety** | 类型能防住什么错误，又有什么做不到？ |
| 12–41 | **`std::optional`** | 函数可能找不到结果，怎样设计返回类型？ |
| 42–50 | **Enums / `enum class`** | 如何表达一组有限的命名状态，而不是魔法数字？ |
| 51–52 | Recap / Up Next | 怎样把两种工具组合成可靠接口？ |

> [!abstract] 一句话总结
> **类型不只是“数据存储格式”，还可以表达合法的操作、有效状态和失败可能性。**
>
> `std::optional<T>`：也许有一个 `T`，也许没有。
>
> `enum class E`：选择一个具有名字、彼此有区别的状态类型。

---

# Part I — Type Safety

## 1. 编译器能阻止哪些错误？（Slides 4–7）

讲义首先用一个最简单的例子说明类型检查：

```cpp
int divideByThree(int x) {
    return x / 3;
}

auto result = divideByThree("hello"); // 编译错误
```

函数签名要求 `int`，调用者给的是字符串字面量。编译器能够在代码运行之前识别这种**类型不匹配**。

这体现了类型系统的一个作用：让某些不合法的操作**无法通过编译**。

但类型系统并不自动知道所有运行时约束。例如，`std::vector<int>` 允许表示一个空容器，也允许表示一个非空容器。仅靠这个类型无法证明 `back()` 总是安全。

## 2. 编译通过也可能出现 Undefined Behavior（Slides 8–10）

讲义中的函数：

```cpp
void removeOddsFromEnd(std::vector<int>& v) {
    while (v.back() % 2 == 1) {
        v.pop_back();
    }
}
```

输入：

```cpp
std::vector<int> v{5, 7, 9};
removeOddsFromEnd(v);
```

算法从末尾删除奇数：`9 → 7 → 5`。当数组被删空后，下一次循环条件又会调用 `v.back()`。

**问题**：对空 `std::vector` 调用 `back()` 违反其前置条件，行为未定义（Undefined Behavior, UB）。

讲义的修复方法：

```cpp
void removeOddsFromEnd(std::vector<int>& v) {
    while (!v.empty() && v.back() % 2 == 1) {
        v.pop_back();
    }
}
```

关键在于内置 `&&` 的**短路求值**：

1. 先检查 `!v.empty()`。
2. 如果为假，整个条件已经为假，**不会求值**右侧的 `v.back()`。
3. 因此只有非空时才访问尾元素。

> [!warning] 类型安全的边界
> `std::vector<int>` 的类型本身并不区分“有元素”和“无元素”。
> 
> **类型安全可以减少错误，但不会消除所有运行时前置条件。**

---

# Part II — `std::optional<T>`

## 3. 为什么返回 `-1` 不够好？（Slides 12–15）

搜索函数的传统写法：

```cpp
int findIndex(const std::vector<int>& v, int target) {
    for (std::size_t i = 0; i < v.size(); ++i) {
        if (v[i] == target) {
            return static_cast<int>(i);
        }
    }
    return -1;
}
```

调用：

```cpp
findIndex({2, 4, 6}, 4); // 1
findIndex({2, 4, 6}, 9); // -1
```

这里 `-1` 是 **Sentinel Value（哨兵值）**：用某个特殊整数代表“未找到”。

它的问题：

- 返回类型 `int` 并没有告诉调用者：“这个函数可能失败”。
- 调用者必须记住 `-1` 约定。
- 一旦忘记判断，就可能用非法下标访问数组。
- “没有值”和“一个整数值”被混在同一个类型里。

> [!tip] Sentinel 不是一概错误
> 某些 API 和性能关键场景仍然合理地使用特殊标记；但当“缺失”本身是一种重要语义时，`std::optional` 往往提供更清晰的接口。

## 4. Optional 的数学直觉（Slides 16–19）

C++17 提供：

```cpp
#include <optional>

std::optional<int> a = 42;
std::optional<int> b = std::nullopt;
```

其中：

- `a` **有值**，内容是整数 `42`。
- `b` **没有值**。

可以把它理解为一个额外包含“空状态”的类型：

$$
\operatorname{Optional}(T)=\{\text{None}\}\ \cup\ \{\text{Some}(t):t\in T\}.
$$

这两个表达式完全不同：

```cpp
std::optional<int> a = -1;       // 有值，值就是 -1
std::optional<int> b = std::nullopt; // 没有值
```

`std::nullopt` 也**不是** `nullptr`，不能把它赋给 `int*`：

```cpp
int* ptr = std::nullopt; // 错误
```

### 4.1 创建与重置

```cpp
std::optional<int> score = std::nullopt;
score = 106;          // 现在包含 106
score = std::nullopt; // 再次变为空
```

还可以调用 `score.reset()` 清空状态。

> [!note] 它是不是一个指针？
> `std::optional<T>` 是一个值包装类型，不是指针，也不等于 `std::unique_ptr<T>`。它通常直接在 Optional 对象内部管理所包含的 `T` 的生命周期，而不是要求为每个值动态分配内存。

## 5. 检查 Optional 是否有值（Slides 20–22）

```cpp
std::optional<int> a = 5;
std::optional<int> b = std::nullopt;

std::cout << a.has_value(); // 1
std::cout << b.has_value(); // 0
```

两种常见写法：

```cpp
if (a.has_value()) {
    // 有值
}

if (a) {
    // 同样表示有值
}
```

`if (a)` 检查的是 Optional 是否包含值，**不检查内部数值是否为真**：

```cpp
std::optional<int> zero = 0;
std::optional<bool> flag = false;

assert(zero.has_value());
assert(static_cast<bool>(zero));
assert(flag.has_value());   // flag 包含值 false
assert(!flag.value());      // 内部存储的 bool 确实为 false
```

这是本讲非常容易考的陷阱。

## 6. 如何取值？`.value()` vs `*opt`（Slides 23–24）

```cpp
std::optional<int> num = 106;

std::cout << num.value(); // 106
std::cout << *num;        // 106
```

但对于空 Optional：

```cpp
std::optional<int> empty = std::nullopt;

empty.value(); // 抛出 std::bad_optional_access
*empty;        // 未定义行为
```

| 接口 | Optional 有值 | Optional 没值 |
|---|---|---|
| `has_value()` | `true` | `false` |
| `if (opt)` | `true` | `false` |
| `.value()` | 取得内部值的引用 | 抛 `std::bad_optional_access` |
| `*opt` | 取得内部值的引用 | **Undefined Behavior** |
| `.value_or(x)` | 返回包含的值 | 返回备用值 `x` |

推荐：

```cpp
auto index = findIndex(values, 20);
if (index) {
    std::cout << "Found at " << *index << '\n';
} else {
    std::cout << "Not found\n";
}
```

> [!important] 不要把 Optional 当作“自动防错容器”
> 返回类型清楚标明了“结果可能缺失”，但调用者依然需要主动检查。类型系统**降低风险**，并不自动阻止所有误用。

## 7. `.value_or()`：提供默认值（Slides 27–29）

```cpp
std::optional<int> a = 8;
std::optional<int> b = std::nullopt;

std::cout << a.value_or(99); // 8
std::cout << b.value_or(99); // 99
```

讲义自测：

```cpp
std::optional<int> a = std::nullopt;
std::optional<int> b = 5;
std::cout << a.value_or(10) << " ";
std::cout << b.value_or(10) << " ";
std::cout << b.has_value();
```

答案：

```text
10 5 1
```

`value_or()` 通常返回一个 `T` 值；它与取得内部引用的 `.value()` 不完全相同。

## 8. `safeBack`：用返回类型表达空容器（Slides 32–33）

讲义提供的是一个**自定义辅助函数**，不是 `std::vector` 自带的成员函数：

```cpp
std::optional<int> safeBack(const std::vector<int>& v) {
    if (v.empty()) {
        return std::nullopt;
    }
    return v.back();
}
```

因此：

```cpp
std::vector<int> empty;
auto last = safeBack(empty);
assert(!last.has_value());
```

与 `std::vector<int>::back()` 的重要差别：这个 `safeBack` 返回元素的**值副本**，而不是对容器元素的引用。

> [!note] 延伸：为什么不写 `std::optional<int&>`？
> 标准 C++17 的 `std::optional` 不支持直接用引用类型 `T&` 作为模板参数。需要表达“可有可无的引用”时，可以考虑 `std::optional<std::reference_wrapper<T>>` 等接口；这并非本讲 Slides 的重点。

## 9. `findIndex` 的正式 Optional 版本（Slides 35–36）

```cpp
std::optional<std::size_t> findIndex(
    const std::vector<int>& values,
    int target
) {
    for (std::size_t i = 0; i < values.size(); ++i) {
        if (values[i] == target) {
            return i;
        }
    }
    return std::nullopt;
}
```

新签名是：

```cpp
std::optional<std::size_t> findIndex(...);
```

它直接表达了：“结果可能是一个位置，也可能不存在”。

对比：

| 方案 | 成功 | 失败 | 失败状态是否体现在返回类型中 |
|---|---|---|---|
| 返回 `int` | 索引 | 特殊值 `-1` | 否 |
| 返回 `std::optional<std::size_t>` | 有值的 Optional | `nullopt` | 是 |

### 9.1 适用情形（Slides 37–38）

- **Searching**：结果可能找不到。
- **Parsing**：输入可能无法解析。
- **Configuration**：设置项可能未提供。

权衡：调用者必须面对“无值”的情况；`.value()` 和解引用仍需正确使用。

## 10. C++23 扩展：Optional 的链式操作（Slides 39–41）

> [!note] 了解即可：本课程练习仍采用 C++17

C++23 进一步加入：

- `transform`：有值时把 `T` 映射到新的值类型。
- `and_then`：有值时调用一个**返回 Optional 的函数**。
- `or_else`：无值时提供一个**返回 Optional 的后备操作**。

```cpp
// C++23 示例，不要使用 -std=c++17 编译
std::optional<int> x = 8;
auto squared = x.transform([](int n) {
    return n * n;
});
// squared 包含 64
```

它与之前学习的 `std::views::transform` 有“组合操作”的思想联系，但两者作用的对象和 API 并不相同。

---

# Part III — Enums 与 `enum class`

## 11. 魔法数字有什么问题？（Slides 42–44）

```cpp
int trafficLight = 2;
if (trafficLight == 2) {
    std::cout << "Go!";
}
```

问题：

- `2` 究竟代表红灯、黄灯还是绿灯？
- 编译器也不会阻止：`trafficLight = 100;`
- 代码的业务含义依赖调用者记住某套隐含约定。

讲义给出的方向是：使用**有意义的命名枚举值**。

## 12. `enum class` 的语法（Slides 45–46）

```cpp
enum class TrafficLight {
    Red,
    Yellow,
    Green
};

TrafficLight light = TrafficLight::Green;
```

`TrafficLight` 现在是一个独立的枚举类型，使用 `TrafficLight::Red` 这样的带作用域的名字。

不能直接把普通整数赋给枚举：

```cpp
TrafficLight light = TrafficLight::Red;
// light = 2; // 编译错误
light = TrafficLight::Green;
```

这比用 `int` 保存状态更清楚、更安全。

## 13. `enum` 与 `enum class` 的区别（Slide 47）

传统枚举：

```cpp
enum Color { Red, Blue };
Color c = Red;
int n = c; // 可以隐式转换为 int
```

作用域枚举：

```cpp
enum class Color { Red, Blue };
Color c = Color::Red;
// int n = c; // 编译错误
int n = static_cast<int>(c); // 显式转换才可以
```

| 特性 | `enum` | `enum class` |
|---|---|---|
| 枚举名的作用域 | 枚举项可进入外围作用域 | 使用 `Color::Red` 这类限定名 |
| 隐式转成整数 | 允许 | 不允许 |
| 不同枚举类型误混的风险 | 较高 | 较低 |
| 现代 C++ 常见推荐 | 兼容旧代码时使用 | 一般优先选用 |

## 14. 显式数值（Slide 48）

```cpp
enum class ErrorCode {
    None = 0,
    NotFound = 404,
    ServerError = 500
};

auto code = ErrorCode::NotFound;
int n = static_cast<int>(code); // 404
```

命名值对应整数，但枚举类型不会隐式变成 `int`。

> [!warning] 一个语言层面的边界（延伸）
> `enum class` 不代表在机器表示上“绝不可能出现未命名的整数”。通过显式转换，例如 `static_cast<TrafficLight>(100)`，在允许的底层类型范围内可能构造出不对应任何命名枚举项的值。因此 `switch` 仍然需要考虑遗漏分支和异常输入。

## 15. 为什么 `switch` 特别适合 enum class？（实践延伸）

```cpp
TrafficLight next(TrafficLight light) {
    switch (light) {
    case TrafficLight::Red:    return TrafficLight::Green;
    case TrafficLight::Green:  return TrafficLight::Yellow;
    case TrafficLight::Yellow: return TrafficLight::Red;
    }
    // 如果收到未命名的枚举数值，仍需约定如何处理。
    throw std::invalid_argument("unknown TrafficLight");
}
```

因为枚举项是有限的具名分支，编译器能提供遗漏分支警告。

例如新增：

```cpp
enum class TrafficLight {
    Red,
    Yellow,
    Green,
    FlashingYellow
};
```

而没有更新 `switch`，可以用：

```bash
g++ -std=c++17 -Wall -Wextra -Wswitch-enum main.cpp
```

要求遗漏分支直接视为编译错误：

```bash
g++ -std=c++17 -Wall -Wextra -Werror=switch-enum main.cpp
```

> [!important] 穷尽性检查不是默认强制规则
> C++17 不要求所有枚举 `switch` 必须穷尽所有成员。`-Wswitch-enum` 是编译器诊断能力，不是语言层面绝对的穷尽类型保证。编写一个“意图处理所有命名状态”的 `switch` 时，不要仅靠宽泛的 `default` 掩盖新增枚举项。

---

# Part IV — 三道练习：你的实际实现

> [!success] 实践进度
> 你依次完成了 `findIndex`、`parseTrafficLight`、`nextTrafficLight`。这里保留最后一次提交的核心逻辑，并解释设计选择；下面的完整测试程序是把你的代码整理合并后的版本。

## 16. Exercise 1 — Safe Search

### 题目

实现：

```cpp
std::optional<std::size_t> findIndex(
    const std::vector<int>& values,
    int target
);
```

要求找不到返回 `nullopt`，找到时返回**第一次出现的索引**；空容器也应安全处理。

### 你的初版写法

```cpp
if (values[i] == target) {
    return std::optional<std::size_t>(i);
}
```

这本来就是正确的：显式创建一个带值的 Optional。

后来改成更简洁的：

```cpp
if (values[i] == target) {
    return i;
}
```

原因：函数返回类型已经是 `std::optional<std::size_t>`，可以用 `std::size_t` 值构造 Optional。

### 最终实现

```cpp
std::optional<std::size_t> findIndex(
    const std::vector<int>& values,
    int target
) {
    for (std::size_t i = 0; i < values.size(); ++i) {
        if (values[i] == target) {
            return i;
        }
    }
    return std::nullopt;
}
```

测试重点：

```cpp
std::vector<int> v{10, 20, 30, 20};
assert(findIndex(v, 20) == 1); // 第一次出现
assert(!findIndex(v, 99));     // 未找到
assert(!findIndex({}, 10));    // 空容器
assert(findIndex(v, 10) == 0); // index 0 也是“有值”
```

> [!tip] 为什么选 `std::size_t`？
> 它是容器大小和索引相关的自然整数类型，与 `v.size()` 一致。但请记住：`std::size_t` 并不自动保证索引小于 `v.size()`；“Optional 有值”也不自动保证索引不会越界。

## 17. Exercise 2 — TrafficLight Parser

### 类型与函数签名

```cpp
enum class TrafficLight {
    Red,
    Yellow,
    Green
};

std::optional<TrafficLight> parseTrafficLight(
    const std::string& input
);
```

### 你的最终实现

```cpp
std::optional<TrafficLight> parseTrafficLight(
    const std::string& input
) {
    if (input == "red")    return TrafficLight::Red;
    if (input == "green")  return TrafficLight::Green;
    if (input == "yellow") return TrafficLight::Yellow;
    return std::nullopt;
}
```

设计要点：

- 成功时返回**枚举值**，而不是 `0/1/2`。
- 解析失败返回 `nullopt`，而不是一个魔法错误码。
- 字符串匹配**区分大小写**：`"red"` 成功，`"RED"` 失败。
- 用返回类型同时表达“成功后的值域”与“可能失败”。

对应的数学接口可写成：

$$
\operatorname{parseTrafficLight}:\text{String}\to\operatorname{Optional}(\text{TrafficLight}).
$$

### 重要的比较语法

```cpp
auto yellow = parseTrafficLight("yellow");
assert(yellow == TrafficLight::Yellow);
```

这在 C++17 中合法，因为 `std::optional` 提供了与其内部值比较的运算符；当有值且内部值等于 `TrafficLight::Yellow` 时返回 `true`。

## 18. Exercise 3 — TrafficLight State Machine

状态转移约定：

```text
Red → Green → Yellow → Red → ...
```

实现：

```cpp
std::optional<TrafficLight> nextTrafficLight(
    const std::string& input
) {
    std::optional<TrafficLight> parsed = parseTrafficLight(input);
    if (!parsed) {
        return std::nullopt;
    }

    switch (parsed.value()) {
    case TrafficLight::Red:
        return TrafficLight::Green;
    case TrafficLight::Green:
        return TrafficLight::Yellow;
    case TrafficLight::Yellow:
        return TrafficLight::Red;
    }
    return std::nullopt;
}
```

你这里成功组合了两个职责：

1. `parseTrafficLight` 负责**输入解析**。
2. `nextTrafficLight` 负责**状态转移**。

尤其正确的是：

```cpp
if (!parsed) return std::nullopt;
```

必须先确认 Optional 含值，再进入：

```cpp
switch (parsed.value())
```

否则 `.value()` 可能因空值而抛出异常。

`switch` 的每个分支直接 `return`，不需要额外写 `break`。

最后的 `return std::nullopt` 也处理了非常规的枚举值路径；不过对于新增的**命名枚举成员**，应该认真更新 `switch`，而不是悄悄让它走失败分支。

### 你的测试组织方式

你将之前的测试保留在独立的 `main1()`、`main2()` 中，并在真正的 `main()` 内调用它们。这在 C++ 中是合法的；**只有名称为 `main` 的函数是程序入口**。

---

# Part V — 可独立运行的完整 C++17 示例

下面是将你最后通过的三个函数与测试整理到一个文件的版本。

```cpp
#include <cassert>
#include <cstddef>
#include <iostream>
#include <optional>
#include <string>
#include <vector>

enum class TrafficLight {
    Red,
    Yellow,
    Green
};

std::optional<std::size_t> findIndex(
    const std::vector<int>& values,
    int target
) {
    for (std::size_t i = 0; i < values.size(); ++i) {
        if (values[i] == target) {
            return i;
        }
    }
    return std::nullopt;
}

std::optional<TrafficLight> parseTrafficLight(
    const std::string& input
) {
    if (input == "red")    return TrafficLight::Red;
    if (input == "green")  return TrafficLight::Green;
    if (input == "yellow") return TrafficLight::Yellow;
    return std::nullopt;
}

std::optional<TrafficLight> nextTrafficLight(
    const std::string& input
) {
    auto parsed = parseTrafficLight(input);
    if (!parsed) {
        return std::nullopt;
    }

    switch (parsed.value()) {
    case TrafficLight::Red:
        return TrafficLight::Green;
    case TrafficLight::Green:
        return TrafficLight::Yellow;
    case TrafficLight::Yellow:
        return TrafficLight::Red;
    }
    return std::nullopt;
}

void testFindIndex() {
    std::vector<int> values{10, 20, 30, 20};

    auto a = findIndex(values, 20);
    auto b = findIndex(values, 99);
    auto c = findIndex({}, 10);
    auto d = findIndex(values, 10);

    assert(a.has_value() && *a == 1);
    assert(!b.has_value());
    assert(!c.has_value());
    assert(d.has_value() && *d == 0);
    std::cout << "Safe Search passed!\n";
}

void testParser() {
    assert(parseTrafficLight("red") == TrafficLight::Red);
    assert(parseTrafficLight("yellow") == TrafficLight::Yellow);
    assert(parseTrafficLight("green") == TrafficLight::Green);

    assert(!parseTrafficLight("blue"));
    assert(!parseTrafficLight(""));
    assert(!parseTrafficLight("RED"));
    std::cout << "Parser passed!\n";
}

void testStateMachine() {
    assert(nextTrafficLight("red") == TrafficLight::Green);
    assert(nextTrafficLight("green") == TrafficLight::Yellow);
    assert(nextTrafficLight("yellow") == TrafficLight::Red);

    assert(!nextTrafficLight("blue"));
    assert(!nextTrafficLight(""));
    std::cout << "State Machine passed!\n";
}

int main() {
    testFindIndex();
    testParser();
    testStateMachine();
    std::cout << "All tests passed!\n";
}
```

编译命令：

```bash
g++ -std=c++17 -Wall -Wextra -Wpedantic -Werror -Wswitch-enum \
    lecture15.cpp -o lecture15
./lecture15
```

预期输出：

```text
Safe Search passed!
Parser passed!
State Machine passed!
All tests passed!
```

如需运行时检查，可以另外加上 `-fsanitize=address,undefined -g`；不过对本次三个主要是类型与状态处理的函数，最重要的还是**边界输入和接口语义**测试。

---

# Part VI — 反思与常见易错点

## 19. 本讲容易混淆的六对概念

| 易混点 | 正确理解 |
|---|---|
| `std::nullopt` vs `nullptr` | Optional 的空标记 vs 指针空值 |
| `std::optional<int>{0}` vs `nullopt` | 有值（值为 0）vs 没有值 |
| `if (opt)` vs `if (*opt)` | 检查是否包含值 vs 检查内部值的布尔含义（后者须先确认非空） |
| `.value()` vs `*opt` | 空时抛异常 vs 空时 UB |
| `enum` vs `enum class` | 传统枚举可隐式转换整数，作用域枚举不可以 |
| 名义上的枚举成员 vs 所有可能底层值 | `enum class` 提供命名与类型隔离，但显式转换仍可能得到未命名值 |

## 20. 为什么这个主题比语法更重要？

你这一讲完成的三个函数：

```cpp
std::optional<std::size_t> findIndex(...);
std::optional<TrafficLight> parseTrafficLight(...);
std::optional<TrafficLight> nextTrafficLight(...);
```

一个好的函数签名，能够在调用之前传达约束：

- **索引类型**：`std::size_t`，避免含糊地返回任意 `int`。
- **值域**：`TrafficLight`，告诉调用者返回的是交通灯状态。
- **失败状态**：`std::optional<T>`，提醒调用者结果可能不存在。

组合之后，不必把业务约定藏在注释或“魔法数字”里。

**但类型并不是形式化证明**：即使 Optional 有值，索引仍可能越界；即使使用枚举，也需要保证状态转移逻辑正确。

---

# Part VII — 自测题与答案

> [!question]- Q1. `std::optional<int> x = 0; if (x)` 是真还是假？
> **真。** 它包含一个整数 0。`if (x)` 检查“有无值”，不是值是否非零。

> [!question]- Q2. `std::optional<bool> flag = false; if (flag)` 会进入分支吗？
> **会。** `flag` 包含一个值，尽管该值为 `false`。如果想判断内部布尔值，应先确认有值，再读取 `*flag`。

> [!question]- Q3. 空 Optional 调用 `.value()` 与 `*opt` 分别会怎样？
> `.value()` 抛出 `std::bad_optional_access`；`*opt` 在空 Optional 上属于未定义行为。

> [!question]- Q4. 为什么用 `-1` 表示搜索失败可能不好？
> 因为返回类型 `int` 无法揭示失败可能性，调用者必须记住哨兵约定，容易误用索引。

> [!question]- Q5. 为什么 `return i;` 能用于 `std::optional<std::size_t>` 的返回函数？
> 返回表达式的 `std::size_t` 可以用于构造 `std::optional<std::size_t>`。显式写 `return std::optional<std::size_t>(i);` 也正确，但更冗长。

> [!question]- Q6. `std::optional<int> x = std::nullopt; x.value_or(10)` 返回什么？
> `10`。如果 `x = 5`，就返回 `5`。

> [!question]- Q7. 为什么 `std::optional<int> safeBack(...)` 和 `vector::back()` 不完全一样？
> 前者返回一个可能不存在的 **int 值副本**，后者要求容器非空并返回尾元素的**引用**。

> [!question]- Q8. `enum class TrafficLight` 能隐式赋值整数 2 吗？
> **不能。** 需要使用枚举项 `TrafficLight::Green` 等，或显式执行整数到枚举类型的转换（后者可能破坏命名状态的语义约束）。

> [!question]- Q9. 为什么 `switch` 加入新枚举项后仍可能编译成功？
> C++17 默认不强制处理所有枚举项。可以使用 `-Wswitch-enum`，需要时结合 `-Werror=switch-enum`，让遗漏分支更容易被发现。

> [!question]- Q10. 如何理解返回 `std::optional<TrafficLight>`？
> 函数可能失败；成功时结果是一个**具备明确类型语义**的交通灯状态。两个概念由类型组合表达。

> [!question]- Q11. `std::optional<TrafficLight> parsed` 能直接放进 `switch(parsed)` 吗？
> **不能直接这样用**。`switch` 的控制表达式需要枚举或整数类型；先检查 `parsed` 非空，再使用 `switch(*parsed)` 或 `switch(parsed.value())`。

> [!question]- Q12. 讲义最后预告了什么？
> **RAII、Smart Pointers 和 Building C++ Projects**。这与之前学过的资源所有权、Rule of Zero / Five 相互联系。

---

# Part VIII — 本讲完成清单

- [x] 明白 Type Safety 能捕获类型错误，但不能自动证明所有运行时前置条件。
- [x] 理解 Sentinel Value 的用途与局限。
- [x] 会创建 `std::optional<T>` 与 `std::nullopt`。
- [x] 理解 `has_value()`、`if (opt)`、`value()`、`*opt`、`value_or()`。
- [x] 理解空 Optional 解引用与 `.value()` 的不同错误行为。
- [x] 完成 Safe Search，正确处理空容器、重复元素和索引 0。
- [x] 理解传统 `enum` 与 `enum class` 的类型差异。
- [x] 完成 TrafficLight Parser。
- [x] 完成 `switch` + Optional 状态转移。
- [x] 了解 `-Wswitch-enum` 的穷尽性诊断。
- [x] 了解 C++23 Optional 链式操作（不要求 C++17 实现）。

> [!success] Lecture 15 完成
> 核心收获并不是记住两个头文件，而是开始主动设计**让非法状态更难表达**的 C++ 接口。
>
> **下一步（讲义预告）**：RAII、Smart Pointers、Building C++ Projects。与此前 [[CS106L_Lecture_13_Move_Semantics|Move Semantics]] 和手写 MiniVector 的所有权管理自然衔接。
