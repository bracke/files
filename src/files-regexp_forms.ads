with Guikit.Regexp_Forms;

with Files.Regexp_Wording;

--  Guikit's regexp helper in files' words: the main window's overlay
--  (Files.Overlays.Regexp_Helper) and the compare window's dialog
--  (Files.Regexp_Dialog) both show it.
package Files.Regexp_Forms is new Guikit.Regexp_Forms (Text => Files.Regexp_Wording.Text);
