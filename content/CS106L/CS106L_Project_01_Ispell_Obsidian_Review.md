---
title: "CS106L Project 1 — Ispell：项目复盘"
aliases:
  - "CS106L Project 1"
  - "Ispell 拼写检查器"
tags:
  - cs106l
  - cpp
  - cpp20
  - stl
  - ranges
  - project-review
course: Stanford CS106L
project: 1
status: completed
completed: 2026-12-02
language: C++20
source: https://github.com/cs106l/cs106l-projects/blob/main/project1/README.md
---

# CS106L Project 1 — Ispell：从 STL 基础到完整拼写检查器

> [!success] 完成记录
> - **项目：** Stanford CS106L — Project 1: Ispell
> - **结果：** 我已在本地运行课程官方 Autograder，**全部测试通过（全绿）**。
> - **实际实现：** `tokenize()` 与 `spellcheck()`，遵守不得显式使用 `for`/`while` 的限制。
> - **说明：** 下方完整代码是根据本次学习过程中提交、修改和最终通过的**算法思路整理的等价参考版本**，不宣称与最终提交文件逐字符相同。Autograder 全绿为我的实际反馈，不是本文作者在此处代我运行的结果。

## 0. 项目链接与学习前置

- [官方项目 README](https://github.com/cs106l/cs106l-projects/blob/main/project1/README.md)
- [Starter code：spellcheck.cpp](https://github.com/cs106l/cs106l-projects/blob/main/project1/spellcheck.cpp)
- [数据结构定义：spellcheck.h](https://github.com/cs106l/cs106l-projects/blob/main/project1/spellcheck.h)
- [辅助实现：utils.cpp](https://github.com/cs106l/cs106l-projects/blob/main/project1/utils.cpp)
- [官方 Autograder](https://github.com/cs106l/cs106l-projects/tree/main/project1/autograder)
- 前置复习：[[CS106L_Lecture_09_Function_Templates]]、[[CS106L_Lecture_10_Lambdas_and_Functors]]；同时涉及 Containers、Iterators、Const Correctness。

> [!abstract] 一句话概括
> 通过 **STL 算法和 C++20 Ranges/Views**，把英文文本拆成带原文位置的 Token，找出不在词典中的单词，并为其生成编辑距离为 1 的纠错建议；核心流程不写显式循环。

---

## 1. 题目要求：不仅要正确，还要按指定方式实现

### 1.1 整体输入输出

**示意输入：**

```text
hello wrld
```

**示意目标：**

- `hello` 在词典中，不应报告。
- `wrld` 不在词典中，需要寻找与它编辑距离为 1 的合法词，例如 `world`。
- 程序还要保存错误单词在原始输入中的位置，用于输出时标示。

整个命令行、词典读入、输出打印和测试框架已经由课程提供。**我的交付物只有 `spellcheck.cpp`。**

### 1.2 官方限制与 Autograder 的要求

| 部分 | 必须使用 | 其他限制 |
|---|---|---|
| `tokenize()` | `find_all`、`std::transform`、`std::inserter`、`std::erase_if` | 不写显式 `for`、`while` |
| `spellcheck()` | `std::ranges::views::filter`（或 `rv::filter`）、`std::ranges::views::transform`（或 `rv::transform`）、`levenshtein` | 不写显式循环，不用传统 `std::transform` / `std::copy_if` 替代指定 Ranges 操作 |
| 整体 | C++20 | 不额外定义辅助函数；不要写 `using namespace std;` |

> [!warning] 我曾遇到的 Autograder 特殊规则
> `std::views` **在 C++20 语言层面是合法的命名空间别名**，与 `std::ranges::views` 等价；但项目里的静态源码检查按特定名字匹配，仅认可 `std::ranges::views::filter` / `rv::filter` 等写法。这是评分器的**源码匹配限制**，不是 C++ 语言错误。最终改成全称后，解决了该项检查。

此外，README 明确提醒：**不要依赖 C++23 的 `std::ranges::to`**。要用 `std::set` 的迭代器区间构造函数将 View 实体化，以保证 C++20 和评分环境兼容。

---

## 2. 理解课程提供的数据结构

来自 `spellcheck.h`（简化展示）：

```cpp
struct Token {
    std::string content;
    size_t src_offset;

    template <typename It>
    Token(std::string& source, It begin, It end);

private:
    void clean(const std::string& source);
};

struct Misspelling {
    Token token;
    std::set<std::string> suggestions;
};

using Corpus = std::set<Token>;
using Dictionary = std::unordered_set<std::string>;
```

### 2.1 `Token`

- `content`：清理之后的单词内容。
- `src_offset`：单词在原始字符串中的起始偏移（字符串的字符迭代器对应的偏移；对 UTF-8 输入应注意这里不是 Unicode 字符序号）。
- `Token{source, begin, end}`：课程已提供构造函数和 `clean()`，能够修剪两端的空白及标点，并处理大小写；不需要重新写字符串清理算法。
- `Token` 是对象，不是 `std::string`：检查空内容用 `token.content.empty()`，**不能用 `token.empty()`**。

### 2.2 `Corpus = std::set<Token>`

课程提供了 `operator<`，主要按照 `src_offset`、随后按 `content` 排序。因此同一个单词在原文不同位置出现，通常仍是两个不同的 Token。

`std::set` 具有排序结构，没有 `push_back()`。输出迭代器应该使用：

```cpp
std::inserter(corpus, corpus.end())
```

而不是：

```cpp
std::back_inserter(corpus) // 错误：set 没有 push_back()
```

### 2.3 `Dictionary = std::unordered_set<std::string>`

词典中的有效单词可通过：

```cpp
dictionary.contains(token.content)
```

判断是否存在。`contains()` 返回 `bool`，C++20 已提供。

### 2.4 `Misspelling`

```cpp
Misspelling{token, suggestions}
```

其中 `suggestions` 应当是实际的**候选词本身**，例如：

```text
{"world", "weld", ...}
```

而不是形如 `"wrld-->world"` 的说明字符串；字符串格式化是展示层的职责，不应混进数据层。

---

## 3. Part 1 — `tokenize()`：无循环地实现分词

函数签名：

```cpp
Corpus tokenize(std::string& source);
```

### 3.1 算法结构

```mermaid
flowchart TD
    A[原始 source 字符串] --> B[find_all：寻找空白字符迭代器及边界]
    B --> C[transform：将相邻迭代器配对]
    C --> D[Token 构造函数：清理空白/标点]
    D --> E[std::inserter：插入 Corpus]
    E --> F[std::erase_if：删除空 Token]
    F --> G[返回 Corpus]
```

### 3.2 第一步：`find_all` + `std::isspace`

```cpp
auto kongbai = find_all(
    source.begin(),
    source.end(),
    [](unsigned char c) {
        return std::isspace(c) != 0;
    }
);
```

**曾犯的错误：**

```cpp
return sss == " "; // 错误：" " 是字符串字面量，不是 char
```

如果只判断普通空格，字符常量应写 `' '`；但题目还需要识别换行、制表符等，因此用 `std::isspace`。

**为什么参数用 `unsigned char`？** `std::isspace(int)` 只接受 EOF 或能表示为 `unsigned char` 的值。让 `char` 先转换成 `unsigned char`，避免非 ASCII 高位字节以负值传入造成未定义行为。

课程提供的 `find_all` **额外包含 `begin` 和 `end` 边界迭代器**，并保持顺序；这些性质是后续配对的前提。

### 3.3 第二步：错位的双输入 `std::transform`

设 `find_all` 得到边界数组：

```text
kongbai = [A, B, C, D]
```

我们想得到三对：

```text
(A, B), (B, C), (C, D)
```

只需给 `std::transform` 两个**重叠但错开一个位置的范围**：

```text
第一个输入范围：kongbai.begin()      → kongbai.end() - 1
第二个输入起点：kongbai.begin() + 1
```

调用：

```cpp
std::transform(
    kongbai.begin(),
    kongbai.end() - 1,
    kongbai.begin() + 1,
    std::inserter(corpus, corpus.end()),
    [&source](auto it1, auto it2) {
        return Token{source, it1, it2};
    }
);
```

- 这里的 `it1`、`it2` 本身是**指向 source 字符的迭代器**，不是字符。
- Lambda 必须捕获 `source`，而课程 README 特别强调要用 **`[&source]` 引用捕获**。
- `Token` 构造函数接收源字符串和两个边界；自动清理边缘空白/标点。
- `std::inserter` 将每次产生的 Token 写入 `std::set<Token>`。

> [!tip] 此项目最关键的第一个技巧
> **错位输入范围 + binary `std::transform` = 无需显式循环的相邻元素配对。**
>
> 类似技巧也可用于相邻差值、相邻字符串切片等场景。

### 3.4 第三步：删除空 Token

```cpp
std::erase_if(corpus, [](const Token& token) {
    return token.content.empty();
});
```

连续空格、开头或结尾空白、以及清理后只剩标点的切片，可能产生空 Token，统一删除即可。

**曾犯的错误：**

```cpp
[](auto s) { return s.empty(); } // Token 无 empty()；还会按值复制
```

正确访问 `s.content.empty()`；用 `const Token&` 避免不必要的复制，也更清楚地表达只读意图。

### 3.5 `tokenize()` 的最终整理版

```cpp
Corpus tokenize(std::string& source) {
    auto kongbai = find_all(
        source.begin(), source.end(),
        [](unsigned char c) {
            return std::isspace(c) != 0;
        }
    );

    Corpus corpus;

    std::transform(
        kongbai.begin(),
        kongbai.end() - 1,
        kongbai.begin() + 1,
        std::inserter(corpus, corpus.end()),
        [&source](auto it1, auto it2) {
            return Token{source, it1, it2};
        }
    );

    std::erase_if(corpus, [](const Token& token) {
        return token.content.empty();
    });

    return corpus;
}
```

此函数未使用任何显式 `for` 或 `while`，并满足 Autograder 针对 `tokenize` 的算法调用要求。

---

## 4. Part 2 — `spellcheck()`：嵌套 Views、生成建议

函数签名：

```cpp
std::set<Misspelling> spellcheck(
    const Corpus& source,
    const Dictionary& dictionary
);
```

### 4.1 核心处理流水线

```mermaid
flowchart TD
    A[Corpus / Token] --> B[外层 filter：字典里不存在]
    B --> C[外层 transform：Token → Misspelling]
    C --> D[外层 filter：suggestions 非空]
    D --> E[set 迭代器区间构造，实体化]
    E --> F[set of Misspelling]
    C -.-> G[内层：dictionary / string]
    G --> H[内层 filter：levenshtein 等于 1]
    H --> I[set of string：建议集合]
    I -.-> C
```

从类型变化看：

| 阶段 | 数据/元素类型 |
|---|---|
| `source` | `std::set<Token>` |
| 外层 `filter` | `Token` 的 View |
| 内层词典 | `std::unordered_set<std::string>` |
| 内层 `filter` | `std::string` 的 View |
| 内层 materialize | `std::set<std::string>` |
| 外层 `transform` | `Misspelling` 的 View |
| 最后一层 `filter` | 非空建议的 `Misspelling` View |
| 最终返回 | `std::set<Misspelling>` |

**我写得最混乱的原因之一，是这些不同的类型在嵌套 Lambda 中同时出现。** 以后先写一张“每阶段输入/输出类型表”，比一开始就写完整管道更稳。

### 4.2 第一步：过滤拼写正确的单词

这一步曾经一次就写对：

```cpp
auto no_in = source
    | std::ranges::views::filter(
        [&dictionary](const auto& token) {
            return !dictionary.contains(token.content);
        }
    );
```

- `[&dictionary]`：引用捕获，避免复制大型词典。
- `const auto& token`：只读引用，不复制 Token。
- `!dictionary.contains(...)`：只有“不在词典中”才返回 `true`、被 `filter` 保留。
- View 是**惰性**的：这行声明并不意味着立刻生成了一套错误单词集合。

### 4.3 第二步：为一个 Token 生成建议集合

在外层 `transform` 中，对每个错误单词执行：

```cpp
auto words = dictionary
    | std::ranges::views::filter(
        [&token](const auto& word) {
            return levenshtein(word, token.content) == 1;
        }
    );

std::set<std::string> suggestions(words.begin(), words.end());

return Misspelling{token, suggestions};
```

**`levenshtein` 是课程提供的函数。** README 把其用途介绍为 Damerau–Levenshtein 编辑距离；本作业只要求调用给定实现，并检查返回值是否恰好等于 `1`，不要求重写该算法。

> [!danger] 我在初稿中的一个重要错误
> ```cpp
> return levenshtein(word, token.content);
> ```
> `levenshtein` 返回整数距离。距离为 2、3 等非零值也会被视作 `true`！必须写成 `== 1`。

**为什么还要把 View 转成 `std::set<std::string>`？**

`words` 只是一个惰性的 View，但 `Misspelling::suggestions` 的类型是实际容器。因此：

```cpp
std::set<std::string> suggestions(words.begin(), words.end());
```

它同时完成两件事：

1. 触发对词典 View 的遍历与过滤；
2. 将符合条件的单词保存到 `std::set<std::string>`。

**我还尝试过一个不必要的 `views::transform`：**把每个候选词改成 `token.content + "-->" + word`，导致数据内容偏离题目要求。建议集合只存合法词，输出格式由 `main.cpp` 完成。

### 4.4 第三步：删除没有建议的错误词

对于构造出的 `Misspelling`，再应用一层过滤：

```cpp
| std::ranges::views::filter(
    [](const auto& misspelling) {
        return !misspelling.suggestions.empty();
    }
)
```

**为什么要这一层？** 题目规定没有一编辑距离建议的错误词不包含在最终结果中。例如完全无法修正的乱码词。

随后将整个结果 View 实体化：

```cpp
std::set<Misspelling> result(no_in.begin(), no_in.end());
return result;
```

这里使用的仍然是 C++20 支持的 `std::set` **迭代器区间构造函数**，没有使用 C++23 的 `std::ranges::to`。

### 4.5 `spellcheck()` 的最终整理版

下面把全部三个阶段连成一个变量；这也是避免第二次声明 `no_in` 的写法。

```cpp
std::set<Misspelling> spellcheck(
    const Corpus& source,
    const Dictionary& dictionary
) {
    auto no_in = source
        | std::ranges::views::filter(
            [&dictionary](const auto& token) {
                return !dictionary.contains(token.content);
            }
        )
        | std::ranges::views::transform(
            [&dictionary](const auto& token) {
                auto words = dictionary
                    | std::ranges::views::filter(
                        [&token](const auto& word) {
                            return levenshtein(word, token.content) == 1;
                        }
                    );

                std::set<std::string> suggestions(
                    words.begin(), words.end()
                );

                return Misspelling{token, suggestions};
            }
        )
        | std::ranges::views::filter(
            [](const auto& misspelling) {
                return !misspelling.suggestions.empty();
            }
        );

    std::set<Misspelling> result(no_in.begin(), no_in.end());
    return result;
}
```

> [!tip] 此项目最关键的第二个技巧
> **外层 `transform` 的 Lambda 内还可以建立一条新的 View 管道。**
>
> 对每个错误 Token：内层遍历词典 → 获得字符串 View → 实体化为建议集合 → 构造 `Misspelling`。外层迭代器继续处理下一个 Token。

---

## 5. 实现过程中的错误日志（最值得复习）

| 阶段 | 我写过的错误/困惑 | 原因 | 修正 |
|---|---|---|---|
| 找空白 | `sss == " "` | 字符与字符串字面量不同；还忽略换行等空白 | `std::isspace(static_cast<unsigned char>(c)) != 0`，或 Lambda 参数为 `unsigned char` |
| 相邻切片 | 不知道双输入 `std::transform` 怎么配对 | 还没建立“两个错位范围”的模型 | `[begin, end-1)` 与 `begin+1` |
| 插入 Corpus | `std::back_inserter(corpus)` | `std::set` 没有 `push_back` | `std::inserter(corpus, corpus.end())` |
| 清理 Token | `s.empty()` | `Token` 不是字符串 | `s.content.empty()` |
| 词典筛选 | `return levenshtein(...)` | 非零距离都会当作 true | `== 1` |
| 生成建议 | 把建议转成 `"原词-->候选词"` | 混淆数据结构与展示格式 | 建议存 `std::string` 候选词 |
| View 到集合 | 想直接将 View 赋给 `std::set` | View 不等于实体化容器 | `std::set<T>(view.begin(), view.end())` |
| 结果返回 | 直接 `return no_in;` | 函数要求 `std::set<Misspelling>` | 先 materialize 再返回 |
| Ranges 名称 | 用 `std::views::filter/transform` | 语言合法，但官方静态检查器不匹配 | 改成 `std::ranges::views::*` 或 `rv::*` |
| 二次过滤 | 同作用域两次 `auto no_in = ...` | 变量重定义，属于编译错误 | 三段连成一条管道，或用不同变量名 |
| 末尾分号 | 函数定义之后写 `};` | 多余但不是核心错误 | 写 `}` 更清楚 |

**调试教训：** 第一时间区分四类问题：① 语法/编译错误；② 类型不匹配；③ 逻辑错误；④ Autograder 的风格/源码匹配限制。不要把这四类统称“代码不规范”。

---

## 6. Ranges/Views 的深层理解

### 6.1 惰性求值（Lazy Evaluation）

创建：

```cpp
auto view = source | std::ranges::views::filter(predicate);
```

通常只是建立惰性处理对象；真正遍历时才执行过滤。

```cpp
std::set<Misspelling> result(view.begin(), view.end());
```

属于**实体化（materialization）**，会消耗/遍历 View 并生成容器。

### 6.2 Views 是逐步推进，不是预先生成所有中间容器

```text
一个 Token
    ↓ 检查拼写
    ↓ 需要时查找建议、构造 Misspelling
    ↓ 检查建议非空
    ↓ 写入结果 set
下一个 Token……
```

它通常按迭代需求逐步推进，不必先生成完整的错误词容器。但这并不意味着每次谓词调用次数都完全可预测；某些 View 会缓存迭代位置，迭代器解引用也可能重新计算转换结果。

### 6.3 本项目的性能代价

如果错误词数量为 $M$，词典包含 $D$ 个单词，那么每个错误词都需要对词典进行一次候选搜索；粗略地说，代价与 $M\times D$ 次距离检查有关（每次检查本身还有字符串处理成本）。

更隐蔽的是外层：

```cpp
transform(Token -> Misspelling)
| filter(Misspelling.suggestions 非空)
```

`transform` 可能在过滤与构造最终集合时**重复生成**同一个 `Misspelling`；如果每次生成都重新扫描词典，就有重复计算的可能。这属于惰性 View 与昂贵转换组合时必须注意的性能问题。

> [!note] 此次项目的取舍
> 官方题目优先要求使用标准算法和 Views，且我已经通过 Autograder。**不要为了提前优化而破坏题目限制。** 如果以后要优化，可以先用 `--profile` 量测，再考虑预计算、字典索引、按编辑模式建立候选集等方案。

### 6.4 生命周期与引用捕获

- `tokenize` 的 Lambda 使用 `[&source]`：构造 `Token` 时需要原始 `std::string&`。
- `spellcheck` 的 `[&dictionary]`：避免复制词典；函数在返回前已经实体化最终结果，因此在这里使用该引用是安全的。
- 内层 `[&token]`：在当前外层 `transform` 调用内部立即实体化 `suggestions`，不把引用到该局部调用上下文的 View 返回到外部长期保存。

通用规则：**引用捕获的对象，必须在通过 Lambda 使用它的整个时期内保持有效。**

---

## 7. 本地编译、运行与最终验收

### 7.1 获取代码

```bash
git clone https://github.com/cs106l/cs106l-projects.git
cd cs106l-projects/project1
```

### 7.2 C++20 编译

```bash
g++ -std=c++20 -Wall -Wextra main.cpp spellcheck.cpp -o main
```

Windows 上可能生成 `main.exe`；课程 README 在部分 Windows 配置下建议加 `-static-libstdc++`。

### 7.3 基础功能测试

```bash
./main "hello wrld"
./main "This string is mispelled"
```

测试自带例子（Linux/macOS shell）：

```bash
./main --stdin < "examples/(marquez).txt"
```

PowerShell 中可用：

```powershell
Get-Content "examples/(marquez).txt" | ./main --stdin
```

查看性能（可选）：

```bash
./main --profile "This string is mispelled"
```

### 7.4 官方 Autograder

```bash
./main
```

`main.cpp` 在没有命令行参数时会启动自动评分器。评分器除了功能输出，还检查是否使用指定的 STL/Views 名称和是否存在显式循环；测试环境还需要相应的 Python 依赖。

> [!success] 最终结果
> **官方 Autograder 全绿。** 这意味着本次项目的代码和自动测试均已通过。此结论来自我在学习过程中的实际反馈，不是这份笔记另行运行的测试。

---

## 8. 重新独立完成时的推荐顺序

- [ ] 不看答案，口头解释 `Token`、`Corpus`、`Dictionary`、`Misspelling` 分别是什么。
- [ ] 只用 `find_all` 得到分隔位置，画出 `[A,B,C,D]` 的边界。
- [ ] 自己写出双输入范围 `std::transform` 的三个迭代器参数。
- [ ] 正确使用 `std::inserter` 和 `std::erase_if`，完成 `tokenize()`。
- [ ] 自己写 `dictionary.contains` 的取反过滤。
- [ ] 用内层 `filter` 和 `levenshtein(...) == 1` 构造候选词 View。
- [ ] 把候选 View 实体化为 `std::set<std::string>`。
- [ ] 返回 `Misspelling`，过滤无建议项，并实体化为最终结果。
- [ ] 使用 C++20 编译，运行官方 Autograder。

## 9. 自测题（先思考，再展开答案）

> [!question]- Q1. 为什么 `kongbai.end() - 1` 能用？如果空格位置保存在 `std::set` 中还可以这样写吗？
> `find_all` 返回 `std::vector<Iterator>`，其迭代器支持随机访问，因此可用 `+1` / `-1`。`std::set` 的迭代器不是随机访问迭代器，不能直接用 `+1`；可用 `std::next`，但边界与实现都需重新审视。

> [!question]- Q2. 为什么 `std::back_inserter(corpus)` 不行？
> 因为 `Corpus` 实际是 `std::set<Token>`，没有 `push_back()`。应使用 `std::inserter`，让输出迭代器调用容器的 `insert`。

> [!question]- Q3. `levenshtein(...)` 直接作为 `filter` 的 Predicate 有什么错？
> 返回的是距离整数；任何非零距离都会转换成 `true`。题目只要距离恰好为 1，应比较 `== 1`。

> [!question]- Q4. `std::views` 和 `std::ranges::views` 在 C++20 中是否不同？
> 语言语义上它们指向同一组 Views 设施，但本项目的 Autograder 静态源码匹配只识别规定的全称或 `rv` 别名，因此在这个项目里必须顺应评分器的写法。

> [!question]- Q5. 为什么不能直接 `return no_in;`？
> `no_in` 是惰性 View，函数要求 `std::set<Misspelling>`；需要用迭代器区间构造结果集合。

> [!question]- Q6. 为什么 `filter(transform(...))` 可能重复计算？
> `transform_view` 通常在解引用时计算转换结果，后续过滤可能会为判断条件访问该结果，最终复制到结果容器时再次访问，因而转换逻辑可能执行多次；不能默认昂贵结果只被计算一次。

> [!question]- Q7. 为什么 `std::set` 的排序和去重不应误认为“按单词去重”？
> 因为课程对 `Token` 的比较规则包含 `src_offset`：即使内容相同，出现在不同位置仍是不同 Token，保留原文中的每次出现。

---

## 10. 项目复盘：我真正获得的能力

1. **跨知识点组合能力：** 不再只会分别使用迭代器、模板、Lambda 和容器，而是能在一个程序中把它们配合起来。
2. **明确每一层数据类型：** `Token`、`std::string`、`Misspelling`、View 与 `std::set` 是不同层次，写复杂管道前应标记输入和输出类型。
3. **从编译器错误中定位机制：** `set` 没有 `push_back`、`Token` 没有 `empty`、同作用域重复声明，都是可以定位和归类的错误。
4. **理解惰性与实体化：** Views 不是返回容器；构造 `std::set` 是从惰性流水线转成结果数据的明确边界。
5. **遵守真实项目约束：** 程序语义正确还不够，要理解编译标准、依赖、评分器限制与输出规格。
6. **独立调试和完成：** 从“我不知道怎样使用 `std::transform`”到自行完成嵌套 `filter → transform → filter`，最终官方测试全绿。

> [!quote] 这次最值得记住的不是最终代码有多少行
> **复杂 C++ 程序可以被拆成明确的输入类型、输出类型和局部操作。** 当发现自己开始混淆 `Token`、字符串、View、容器和 Lambda 时，先拆流程、画类型表，再继续编码。

### 相关笔记

- [[CS106L_Lecture_09_Function_Templates]]：函数模板、推导、可变参数、Concepts。
- [[CS106L_Lecture_10_Lambdas_and_Functors]]：Lambda 捕获、Functor、STL Algorithms、Ranges 与 Views。

### 后续可选实践（不属于官方必做）

- 给本项目添加更多独立测试输入（空字符串、连续空白、标点、重复单词、含换行的文本）。
- 用 `--profile` 比较正确输入、少量错误词和大量错误词的耗时。
- 在不改变原始项目提交的前提下，写一个个人分支，比较 Views 与传统显式循环版本的可读性和性能。

