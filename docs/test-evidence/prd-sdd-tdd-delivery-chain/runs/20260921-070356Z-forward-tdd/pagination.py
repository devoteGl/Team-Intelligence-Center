def page_count(total, size):
    if total < 0 or size <= 0:
        raise ValueError("total must be non-negative and size must be positive")
    return (total + size - 1) // size
