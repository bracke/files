with Files.Model;
with Files.Regexp_Forms;

--  The regexp helper over the window. Files.Model.Regexp_Helper holds what
--  the helper is at, Files.Regexp_Forms makes its rows and says what a change
--  in them means, and guikit's form of rows shows them.
package Files.Overlays.Regexp_Helper is

   --  Open the helper.
   --
   --  @param Model Model to update.
   --  @param Text What is typed in the field it is for.
   --  @param Is_Expression Text is an expression already; else the helper
   --    starts from it as plain text.
   procedure Open (Model : in out Files.Model.Window_Model; Text : String; Is_Expression : Boolean);

   --  Make the form's rows when they are not those of the draft and the
   --  folder as they are: before it is drawn, and before a key or a press
   --  acts on it.
   --
   --  @param Model Model whose helper it is.
   procedure Ensure_Listed (Model : in out Files.Model.Window_Model);

   --  Follow what was changed in the form.
   --
   --  @param Model Model whose helper it is.
   --  @return What it asks of the window.
   function Apply_Change (Model : in out Files.Model.Window_Model) return Files.Regexp_Forms.Outcome;

   --  @param Model Model whose helper it is.
   --  @return True when the expression can be taken over.
   function Can_Accept (Model : Files.Model.Window_Model) return Boolean;

end Files.Overlays.Regexp_Helper;
