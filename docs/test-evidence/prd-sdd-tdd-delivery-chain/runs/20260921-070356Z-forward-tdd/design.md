# Design
状态：ready
使用 pagination.py 的 page_count(total, size) 公共函数，保持签名。
测试边界已确认：通过公开函数返回值/异常验证 AC-01/02，使用 Python unittest。
当前函数对余数和非法范围处理有缺陷，按已确认行为修复。
