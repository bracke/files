with Ada.Strings.Unbounded;

with Files.Model.Regexp_Helper;
with Guikit.Regexp_Builder;

package body Files.Overlays.Regexp_Helper is

   use Ada.Strings.Unbounded;

   procedure Open (Model : in out Files.Model.Window_Model; Text : String; Is_Expression : Boolean) is
      Draft : constant Guikit.Regexp_Builder.Draft := Files.Regexp_Forms.Draft_For (Text, Is_Expression);
   begin
      Files.Model.Regexp_Helper.Open (Model, Draft);
      Ensure_Listed (Model);
      Files.Model.Regexp_Helper.Focus_On (Model, Files.Regexp_Forms.First_Field (Draft));
   end Open;

   procedure Ensure_Listed (Model : in out Files.Model.Window_Model) is
   begin
      if not Files.Model.Regexp_Helper.Is_Listed (Model) then
         Files.Model.Regexp_Helper.List
           (Model,
            Files.Regexp_Forms.Rows_Of
              (Files.Model.Regexp_Helper.Draft_Of (Model), Files.Model.Regexp_Helper.Tried_On (Model)));
      end if;
   end Ensure_Listed;

   function Can_Accept (Model : Files.Model.Window_Model) return Boolean is
     (Files.Regexp_Forms.Is_Right (Files.Model.Regexp_Helper.Draft_Of (Model)));

   function Apply_Change (Model : in out Files.Model.Window_Model) return Files.Regexp_Forms.Outcome is
      use type Files.Regexp_Forms.RF.Change_Kind;
      What   : constant Files.Regexp_Forms.RF.Change := Files.Model.Regexp_Helper.Take_Change (Model);
      Draft  : Guikit.Regexp_Builder.Draft := Files.Model.Regexp_Helper.Draft_Of (Model);
      Focus  : Unbounded_String;
      Answer : Files.Regexp_Forms.Outcome;
   begin
      Files.Regexp_Forms.Follow (Draft, What, Focus, Answer);
      if What.Kind /= Files.Regexp_Forms.RF.Nothing then
         Files.Model.Regexp_Helper.Set_Draft (Model, Draft);
         Ensure_Listed (Model);
         if Length (Focus) > 0 then
            Files.Model.Regexp_Helper.Focus_On (Model, To_String (Focus));
         end if;
      end if;
      return Answer;
   end Apply_Change;

end Files.Overlays.Regexp_Helper;
