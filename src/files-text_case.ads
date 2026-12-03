--  Case: lowering and upper-casing ASCII tokens, folding text a person reads
--  for a case-insensitive match, and the sort key every name list orders by.
package Files.Text_Case is

   --  How paths are matched against stored ones by case
   --  (Files.Settings.Path_References' index). Every path in one folder lies
   --  on the folder's volume, so a caller asking about a folder's items
   --  decides once, for the folder (Path_References.Folding_In), instead of
   --  each lookup asking the item's volume.
   type Path_Folding is
     (Ask_Each_Path,
      --  Each path as its own volume folds names: for paths from anywhere
      --  (the Recent view), or when nobody decided for the folder.
      Match_Exactly,
      --  Exactly as spelled: the folder's volume tells case apart (on a
      --  host whose every volume folds, Windows, still folded).
      Match_Folded);
      --  Without regard to case: the folder's volume folds names.

   --  Text with its ASCII letters lower-cased and every other byte kept, so
   --  UTF-8 passes through untouched: for what is ASCII by definition --
   --  tokens, keys, MIME types, extensions. Text a person reads or types
   --  (names, labels) folds with Fold_Case, which knows every script.
   --
   --  @param Text Text to lower-case.
   --  @return Text with A .. Z lower-cased.
   function To_Lower_Ascii (Text : String) return String;

   --  @param Item One byte of text.
   --  @return Item lower-cased when it is A .. Z, else Item.
   function To_Lower_Ascii (Item : Character) return Character is
     (if Item in 'A' .. 'Z' then Character'Val (Character'Pos (Item) + 32) else Item);

   --  Text in lower case by Unicode's simple mapping, every script alike
   --  ("ДОК" is "док"), with no normalization and no data to load, so it
   --  answers the same everywhere; text that is not valid UTF-8 is lowered
   --  in ASCII only.
   --
   --  @param Text Text to lower.
   --  @return Lowered text.
   function To_Lower_Unicode (Text : String) return String;

   --  Text with its ASCII letters upper-cased and every other byte kept, the
   --  counterpart of To_Lower_Ascii: Ada.Characters.Handling.To_Upper would
   --  map Latin-1 bytes too, mangling a UTF-8 lead byte.
   --
   --  @param Text Text to upper-case.
   --  @return Text with a .. z upper-cased.
   function To_Upper_Ascii (Text : String) return String;

   --  Text folded for a case-insensitive match: every script's letters, not
   --  only Latin-1 (Привет, Łódź, Ελλάδα), and one Unicode form, so a name
   --  stored decomposed (é as e and a combining accent, as older Macs write
   --  it) matches the composed é a user types. The result is for comparing
   --  only -- its length can differ from Text's. Bytes that are not UTF-8
   --  are kept as they are, and the well-formed text around them is folded
   --  all the same: one stray byte (a read cut mid-character) must not cost
   --  the rest its folding.
   --
   --  @param Text Text to fold.
   --  @return Folded text.
   function Fold_Case (Text : String) return String;

   --  Return a case-insensitive, accent-folded sort key for Text, the one key
   --  every name list sorts by (listings, the application picker). Every
   --  script's letters fold to lower case (Ada's own Unicode tables), and an
   --  accent or other combining mark is dropped, whether it is stored as a
   --  mark of its own (decomposed, as macOS and many SMB servers write names)
   --  or within a precomposed letter: the Latin, Greek and Cyrillic letters
   --  and the voiced kana fold to their base letter (a-with-umlaut becomes a,
   --  sharp-s becomes ss, Cyrillic short i becomes i, ga becomes ka), and
   --  decomposed Hangul jamo compose into their syllable. So a name sorts the
   --  same however it is stored, and next to its base letter instead of by
   --  raw UTF-8 byte -- where every non-ASCII name lands after all of a..z.
   --  Deterministic and self-contained: no locale or normalization data is
   --  consulted, so the order never depends on the environment. Bytes that
   --  are not UTF-8 are kept as they are.
   --
   --  @param Text Text to build a sort key for.
   --  @return Folded key; compare keys with String "<".
   function Fold_For_Sort (Text : String) return String;

   --  Whether Folded_Needle (a needle already folded with Fold_Case) occurs
   --  in Haystack after case folding: a filter's match, its text folded once
   --  per keystroke rather than once per item. An ASCII haystack is matched
   --  in place, without folding a copy of it.
   --
   --  @param Haystack Text to search.
   --  @param Folded_Needle Fold_Case of the text to find; "" matches all.
   --  @return True when the needle occurs in Haystack case-insensitively.
   function Contains_Folded (Haystack : String; Folded_Needle : String) return Boolean;

   --  @param Text Text to inspect.
   --  @return True when every byte of Text is ASCII (below 128), so it folds
   --    by lowering its letters alone.
   function Is_Ascii (Text : String) return Boolean;
private

   --  To_Upper_Ascii a character at a time, as its String form does.
   --
   --  @param Item Character to upper-case.
   --  @return Item upper-cased when it is an ASCII letter a .. z, else Item.
   function To_Upper_Ascii (Item : Character) return Character is
     (if Item in 'a' .. 'z' then Character'Val (Character'Pos (Item) - 32) else Item);

end Files.Text_Case;
