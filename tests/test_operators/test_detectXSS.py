import pytest


@pytest.mark.unit
@pytest.mark.parametrize("param,input_data,expected_ret,test_name", [
    (b'', b'', 0, 'Test case 1'),
    (b'', b'this is not an XSS', 0, 'Test case 2'),
    (b'', b'<a href="javascript:alert(1)">)', 1, 'Test case 3'),
    (b'', b'<a href="ja\tvascript:alert(1)">x</a>', 1, 'Test case 4'),
    (b'', b'<a href="ja&Tab;vascript:alert(1)">x</a>', 1, 'Test case 5'),
    (b'', b'<a href="ja&#9;vascript:alert(1)">x</a>', 1, 'Test case 6'),
    (b'', b'<a href="ja&#13;vascript:alert(1)">x</a>', 1, 'Test case 7'),
    (b'', b'<a href="ja&NewLine;vascript:alert(1)">x</a>', 1, 'Test case 8'),
    (b'', b'<a href="ja\rvascript:alert(1)">x</a>', 1, 'Test case 9'),
    (b'', b'<a href="ja&#x09;vascript:alert(1)">x</a>', 1, 'Test case 10'),
    (b'', b'<a href="ja&#x0D;vascript:alert(1)">x</a>', 1, 'Test case 11'),
    (b'', b'<form action="ja&Tab;vascript:alert(1)">', 1, 'Test case 12'),
    (b'', b'<button formaction="ja&#9;vascript:alert(1)">x</button>', 1, 'Test case 13'),
    (b'', b'<a href="vb&#9;script:msgbox(1)">x</a>', 1, 'Test case 14'),
    (b'', b'<a href="da&Tab;ta:text/html,<script>alert(1)</script>">x</a>', 1, 'Test case 15'),
    (b'', b'<a href="view&#9;-source:javascript:alert(1)">x</a>', 1, 'Test case 16'),
    (b'', b'<a href="ja&tab;vascript:alert(1)">x</a>', 0, 'Test case 17'),
    (b'', b'<a href="&#330;avascript:alert(1)">x</a>', 0, 'Test case 18'),
])
def test_detectxss_operator(unit_test, param, input_data, expected_ret, test_name):
    """Test the @detectXSS operator with various inputs"""

    result = unit_test.unit_runner.run_operator_test(
        name="detectXSS",
        param=param,
        input_data=input_data,
        expected_ret=expected_ret,
    )

    assert result.success, f"Test '{test_name}' failed: {result.message}"
