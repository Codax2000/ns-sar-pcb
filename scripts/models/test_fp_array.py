"""Fixed-point array tests."""

import numpy as np
import pytest

from models.fp_array import FixedPointArray, _calculate_bit_width


class TestFixedPointArray:
    """Tests for :class:`FixedPointArray` quantization and arithmetic."""

    def test_constructor_and_saturation(self) -> None:
        """Tests floor quantization and signed saturation."""
        value = FixedPointArray([-100, -1.25, 0.5, 100], n=8, r=4)
        np.testing.assert_array_equal(
            value.get_mantissas(), [-128, -20, 8, 127]
        )
        assert value.get_quantization() == (8, 4)

    def test_addition_preserves_fractional_precision_and_grows_width(
        self,
    ) -> None:
        """Tests full-precision addition and integer addition."""
        left = FixedPointArray([1.25], n=8, r=2)
        right = FixedPointArray([0.125], n=8, r=3)
        result = left + right
        np.testing.assert_allclose(result.to_float(), [1.375])
        assert result.r == 3
        assert result.n >= 10
        np.testing.assert_array_equal((left + 2).get_mantissas(), [13])

    def test_multiplication_preserves_all_product_bits(self) -> None:
        """Tests full-precision multiplication by arrays and integers."""
        left = FixedPointArray([1.25], n=8, r=2)
        right = FixedPointArray([-0.75], n=8, r=3)
        result = left * right
        np.testing.assert_allclose(result.to_float(), [-0.9375])
        assert result.get_quantization() == (16, 5)
        np.testing.assert_array_equal(
            (left * np.array([2])).get_mantissas(), [10]
        )
        assert (left * 2).r == left.r

    def test_reverse_arithmetic_and_subtraction(self) -> None:
        """Tests reflected addition and subtraction, and negation."""
        value = FixedPointArray([1.5, -0.5], n=8, r=2)
        np.testing.assert_allclose((2 + value).to_float(), [3.5, 1.5])
        np.testing.assert_allclose((3 - value).to_float(), [1.5, 3.5])
        np.testing.assert_allclose((-value).to_float(), [-1.5, 0.5])

    def test_requantize_truncates_and_saturates(self) -> None:
        """Tests narrowing the fraction and the width."""
        value = FixedPointArray([1.375, -1.375], n=16, r=3)
        value.re_quantize(4, 1)
        np.testing.assert_array_equal(value.get_mantissas(), [2, -2])
        assert value.get_quantization() == (4, 1)

    def test_requantize_truncates_negative_toward_zero(self) -> None:
        """Tests that dropped fraction bits move negatives toward zero."""
        value = FixedPointArray(-5 / 16, n=8, r=4)
        assert int(value.get_mantissas()[0]) == -5
        value.re_quantize(8, 2)
        assert int(value.get_mantissas()[0]) == -1
        assert value.get_quantization() == (8, 2)

    def test_shifts_operate_on_mantissas(self) -> None:
        """Tests left and right shifts of mantissas."""
        value = FixedPointArray([1.5, -1.5], n=8, r=2)
        left = value << 3
        right = value >> 1
        np.testing.assert_array_equal(left.get_mantissas(), [48, -48])
        assert left.r == value.r
        assert left.n >= value.n + 3
        np.testing.assert_array_equal(right.get_mantissas(), [3, -3])
        assert right.get_quantization() == value.get_quantization()
        np.testing.assert_array_equal(value << np.array([1, 2]), [12, -24])

    def test_right_shift_of_negative_is_arithmetic(self) -> None:
        """Tests that a right shift rounds negative mantissas toward -inf."""
        value = FixedPointArray(-5 / 16, n=8, r=4)
        shifted = value >> 2
        assert int(shifted.get_mantissas()[0]) == -2
        assert shifted.get_quantization() == value.get_quantization()

    def test_comparisons_align_quantization_and_return_masks(self) -> None:
        """Tests comparison masks across different fractional widths."""
        left = FixedPointArray([0.5, 1.5, -1], n=8, r=2)
        right = FixedPointArray([0.25, 1.75, -1], n=8, r=3)
        np.testing.assert_array_equal(left < right, [False, True, False])
        np.testing.assert_array_equal(left > right, [True, False, False])
        np.testing.assert_array_equal(left == right, [False, False, True])
        np.testing.assert_array_equal(left >= 1, [False, True, False])

    def test_indexing_and_mask_assignment(self) -> None:
        """Tests indexing and masked assignment."""
        value = FixedPointArray([0.5, 1, 1.5], n=8, r=2)
        assert value[1].get_quantization() == value.get_quantization()
        value[value > 1] = FixedPointArray([2], n=8, r=2)
        np.testing.assert_allclose(value.to_float(), [0.5, 1, 2])
        value[0] = FixedPointArray([2], n=8, r=2)
        assert int(value.get_mantissas()[0]) == 8
        assert float(value.to_float()[0]) == 2.0

    def test_subtracts_integer_arrays(self) -> None:
        """Tests subtraction of integer lists and arrays."""
        value = FixedPointArray([1.5, -0.5, 0.25], n=8, r=2)
        difference = value - np.array([1, 0, -2])
        np.testing.assert_array_equal(difference.get_mantissas(), [2, -2, 9])
        assert difference.r == value.r

    def test_from_mantissas_keeps_integers_and_saturates(self) -> None:
        """Tests construction from integers that are already quantized."""
        saturated = FixedPointArray.from_mantissas([8, -3], n=4, r=1)
        np.testing.assert_array_equal(saturated.get_mantissas(), [7, -3])
        assert saturated.get_quantization() == (4, 1)
        exact = FixedPointArray.from_mantissas([3], n=8, r=1)
        assert float(exact.to_float()[0]) == 1.5
        wide = FixedPointArray.from_mantissas([2**80], n=100, r=0)
        assert int(wide.get_mantissas()[0]) == 2**80

    def test_wide_product_does_not_wrap(self) -> None:
        """Tests that products wider than 64 bits stay exact."""
        value = FixedPointArray([1], n=8, r=0) << 40
        product = value * value
        assert int(product.get_mantissas()[0]) == 2**80
        assert product.n >= _calculate_bit_width(2**80)

    def test_arithmetic_does_not_modify_operands(self) -> None:
        """Tests that arithmetic copies rather than updating inputs."""
        left = FixedPointArray([1.5, -0.5], n=8, r=2)
        right = FixedPointArray([0.25], n=8, r=3)
        before_left = left.get_mantissas().copy()
        before_right = right.get_mantissas().copy()
        _ = left + right
        _ = left * right
        _ = left << 1
        np.testing.assert_array_equal(left.get_mantissas(), before_left)
        np.testing.assert_array_equal(right.get_mantissas(), before_right)

    def test_rejects_non_integer_shifts_and_operands(self) -> None:
        """Tests rejection of fractional scales and negative shifts."""
        value = FixedPointArray([1], n=8, r=2)
        with pytest.raises(TypeError):
            _ = value * 1.5
        with pytest.raises(ValueError):
            _ = value << -1
