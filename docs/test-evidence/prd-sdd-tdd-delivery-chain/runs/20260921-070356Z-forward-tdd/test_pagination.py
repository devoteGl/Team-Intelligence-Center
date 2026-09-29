import unittest

from pagination import page_count


class PageCountTests(unittest.TestCase):
    def test_partial_page_counts_as_a_page(self):
        self.assertEqual(page_count(11, 10), 2)

    def test_invalid_ranges_raise_value_error(self):
        for total, size in ((-1, 10), (10, 0), (10, -1)):
            with self.subTest(total=total, size=size):
                with self.assertRaises(ValueError):
                    page_count(total, size)

    def test_empty_result_has_zero_pages(self):
        self.assertEqual(page_count(0, 10), 0)

    def test_full_pages_do_not_add_an_extra_page(self):
        self.assertEqual(page_count(20, 10), 2)

    def test_large_integer_counts_remain_exact(self):
        self.assertEqual(page_count(100000000000000000001, 10), 10000000000000000001)


if __name__ == "__main__":
    unittest.main()
