from app.services import checks
from app.services.text import edit_ratio, norm_key, normalize, split_sentences, word_count


def test_normalize_nfc_apostrophes_variants_spaces():
    decomposed = "été"  # é décomposé
    assert normalize(decomposed, "fra") == "été"
    assert normalize("ay  ga koy ’habu’ .", "ses") == "ay ga koy 'habu'."
    assert normalize("ñaa ƞa ɳ", "ses") == "ɲaa ŋa ɲ"
    assert normalize("  bonjour \n monde ", "fra") == "bonjour monde"


def test_norm_key_ignores_case_and_final_punctuation():
    assert norm_key("Ay ga koy habu.", "ses") == norm_key("ay ga koy habu", "ses")
    assert norm_key("ay ga koy habu", "ses") != norm_key("ay ga koy habu", "fra")


def test_split_sentences():
    assert split_sentences("Ay ga koy. Ni ga kaa ! Boro go\nhari hoo") == [
        "Ay ga koy.",
        "Ni ga kaa !",
        "Boro go",
        "hari hoo",
    ]
    assert split_sentences("   ") == []


def test_edit_ratio():
    assert edit_ratio("abc", "abc") == 0
    assert 0 < edit_ratio("ay ga koy habu", "ay ga koy habo") < 0.1
    assert edit_ratio("", "") == 0


def test_word_count():
    assert word_count("ay ga koy") == 3
    assert word_count(" , ") == 0


def test_french_detection():
    assert checks.looks_french("Je veux aller au marché avec mon frère")
    assert not checks.looks_french("Ay ga koy habu se")


def test_personal_data_detection():
    assert checks.has_personal_data("appelle-moi au 76 12 34 56")
    assert checks.has_personal_data("ecris à awa@exemple.org")
    assert not checks.has_personal_data("ay ga koy habu")


def test_outside_alphabet():
    assert checks.outside_alphabet("ay ga ç", "abcdefghijklmnopqrstuvwxyz") == ["ç"]


def test_default_alphabet_is_gao_sonray(db):
    # a b c d e f g h i j k l m n ɲ ŋ o p r s š t u w y z ž : ni q, v, x, ni ɛ/ɔ, voyelles nasales ou accents
    assert not checks.basic_checks(db, "Ŋa ga ɲaa šii žee kaa.", "ses").warnings
    warn = checks.basic_checks(db, "Ay ga hõ ɛ kà vaxq.", "ses").warnings
    assert warn[0] == "outside_alphabet:" + "".join(sorted("õɛàvxq"))


def test_basic_checks_blocking(db):
    assert checks.basic_checks(db, "", "ses").blocking == "empty"
    assert checks.basic_checks(db, "ay", "ses").blocking == "too_short"
    assert checks.basic_checks(db, "ay ga " * 100, "ses").blocking == "too_long"
    assert (
        checks.basic_checks(db, "Je vais au marché.", "fra", source_text="je vais au marché.").blocking
        == "identical_to_source"
    )
    assert checks.basic_checks(db, "Je veux aller au marché avec mon frère", "ses").blocking == "french_in_ses"
    r = checks.basic_checks(db, "ay ga koy habu 70 12 34 56", "ses")
    assert r.blocking is None and "personal_data" in r.flags


def test_length_ratio_flag(db):
    assert (
        checks.length_ratio_flag(db, "ay ga", "Une phrase française beaucoup plus longue que la traduction")
        == "length_ratio"
    )
    assert checks.length_ratio_flag(db, "ay ga koy habu", "Je vais au marché") is None
