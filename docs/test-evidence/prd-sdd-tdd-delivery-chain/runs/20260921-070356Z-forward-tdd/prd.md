# Pagination
状态：CONFIRMED
本次测试 fixture 的用户授权：实现下列已确认规则。
AC-01: total 为非负整数，size 为正整数，返回容纳 total 条记录所需的整页数，余数占一页。total=0 返回0。
AC-02: total<0 或 size<=0 时抛出 ValueError。
范围：整数输入；不添加输入类型转换或其他功能。
