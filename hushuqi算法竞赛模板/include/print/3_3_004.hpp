#pragma once

#include "3_3_002.hpp"

// 依赖 3.3.002 懒标记线段树的 LazySeg 与区间加标记 Tag。
struct MinInfo
{
    long long mn = numeric_limits<long long>::max(); // 默认构造为空区间单位元。

    MinInfo() = default;
    MinInfo(long long x) : mn(x)
    {
        // x 是叶子的初始值。
    }

    void apply(const Tag &t)
    {
        // t 是区间增量；统一平移非空区间的最小值。
        mn += t.add;
    }

    friend MinInfo operator+(MinInfo a, MinInfo b)
    {
        // a、b 是相邻区间的信息；返回合并后的最小值。
        return MinInfo(min(a.mn, b.mn));
    }
    // 改最大值时，将 mn/最小值/min/max() 成对换为 mx/最大值/max/lowest()。
    // 全零初值用 AddMinSeg(n, MinInfo(0))；Tag、增量符号与更新方向不变，不需要取反输入。
};

using AddMinSeg = LazySeg<MinInfo, Tag>;
