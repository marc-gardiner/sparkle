from hello import greet


def test_default_greeting():
    assert greet() == "Hello, World!"


def test_named_greeting():
    assert greet("Ada") == "Hello, Ada!"
