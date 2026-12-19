import pytest


@pytest.mark.unit
@pytest.mark.parametrize("input_data,expected_output,expected_ret,test_name", [
    (b'', b'', 1, 'Test case 1'),
    (b'testcase', b'testcase', 1, 'Test case 2'),
    (b"C^at,  /E'tc'/Pa\\sswd", b'cat/etc/passwd', 1, 'Test case 3'),
    (b"localhost;cat /etc/pa'ss'wd", b'localhost cat/etc/passwd', 1, 'Test case 4'),
    (b"localhost\x00;cat /etc/pa'ss'wd", b'localhost\x00 cat/etc/passwd', 1, 'Test case 5'),
    (b'\x00\x00x/..', b'\x00\x00x/..', 1, 'Test case 6'),
    (b'TestCase\x00', b'testcase\x00', 1, 'Test case 7'),
    (b'\x00', b'\x00', 1, 'Test case 8'),
    (b'a;\x00;b', b'a \x00 b', 1, 'Test case 9'),
    (b"cat /etc/pa\x00ss'w'd", b'cat/etc/pa\x00sswd', 1, 'Test case 10'),
])
def test_cmdLine_transformation(unit_test, input_data, expected_output, expected_ret, test_name):
    """Test the cmdLine transformation with various inputs"""

    result = unit_test.unit_runner.run_transformation_test(
        name="cmdLine",
        input_data=input_data,
        expected_output=expected_output,
        expected_ret=expected_ret,
    )

    assert result.success, f"Test '{test_name}' failed: {result.message}"
