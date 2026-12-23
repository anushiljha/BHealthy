"""Ingredient names, written one way: "Fresh JALAPEÑO Peppers" is "fresh jalapeno pepper"."""

from __future__ import annotations

import re
import tomllib
import unicodedata
from functools import cache
from pathlib import Path

HERE = Path(__file__).resolve().parent


@cache
def words_file() -> dict:
    """words.toml, read once."""
    return tomllib.loads((HERE / "words.toml").read_text(encoding="utf-8"))


def singular(word: str) -> str:
    """One word without its plural ending. "asparagus" and "swiss" keep theirs."""
    known = words_file()["spelling"].get(word)
    if known:
        return known
    if len(word) <= 3 or word.endswith(("ss", "us", "is")):
        return word
    if word.endswith("ies"):
        return word[:-3] + "y"
    if word.endswith(("oes", "ches", "shes", "xes", "sses")):
        return word[:-2]
    return word[:-1] if word.endswith("s") else word


@cache
def plain(name: str) -> str:
    """A name in lowercase singular words, with one space between them."""
    text = unicodedata.normalize("NFKD", name.casefold())
    text = "".join(c for c in text if not unicodedata.combining(c))
    text = text.replace("&", " and ").replace("'", "").replace("\u2019", "")
    text = " ".join(singular(word) for word in re.findall(r"[a-z0-9]+", text))
    for apart, together in words_file()["pairs"].items():
        text = replace_words(text, apart, together)
    return text


def replace_words(text: str, old: str, new: str) -> str:
    """Replace whole words only, so "egg" never matches inside "eggplant"."""
    padded = f" {text} ".replace(f" {old} ", f" {new} " if new else " ")
    return " ".join(padded.split())
