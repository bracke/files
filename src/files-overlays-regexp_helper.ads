with Files.Model;

--  The regexp helper's rows, in the current language, and what a change in
--  them does to the expression. Files.Model.Regexp_Helper holds what the
--  helper is at, Files.Regexp_Builder knows the expressions, and guikit's
--  form of rows shows them.
package Files.Overlays.Regexp_Helper is

   --  Open the helper.
   --
   --  @param Model Model to update.
   --  @param Text What is typed in the filter.
   --  @param Is_Expression Text is an expression already; else the helper
   --    starts from it as plain text.
   procedure Open (Model : in out Files.Model.Window_Model; Text : String; Is_Expression : Boolean);

   --  Make the form's rows when they are not those of the draft and the
   --  folder as they are: before it is drawn, and before a key or a press
   --  acts on it.
   --
   --  @param Model Model whose helper it is.
   procedure Ensure_Listed (Model : in out Files.Model.Window_Model);

   --  What a change asks of the window: nothing, to close the helper, or to
   --  take over its expression.
   type Outcome is (Goes_On, Cancelled, Accepted);

   --  Follow what was changed in the form.
   --
   --  @param Model Model whose helper it is.
   --  @return What it asks of the window.
   function Apply_Change (Model : in out Files.Model.Window_Model) return Outcome;

   --  @param Model Model whose helper it is.
   --  @return True when the expression can be taken over.
   function Can_Accept (Model : Files.Model.Window_Model) return Boolean;

end Files.Overlays.Regexp_Helper;
