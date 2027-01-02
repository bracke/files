with Files.Application.Background_Slots;
with Files.File_System.Trash;

package body Files.Application.Trash_Ageing is

   function Look_Through (Path : String; Days : Positive) return Files.Types.String_Vectors.Vector is
      pragma Unreferenced (Path);
   begin
      return Files.File_System.Trash.Delete_Older_Than (Days);
   end Look_Through;

   function Nothing return Files.Types.String_Vectors.Vector is (Files.Types.String_Vectors.Empty_Vector);

   function Always (Value : Files.Types.String_Vectors.Vector) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Sweeper is new Files.Application.Background_Slots
     (Parameters  => Positive,
      Result      => Files.Types.String_Vectors.Vector,
      Work        => Look_Through,
      Failed      => Nothing,
      Handed_Once => Always);

   --  There is one trash: no path tells two requests apart.
   The_Trash : constant String := "trash";

   procedure Poll
     (Owner : Window_Key;
      Days  : Positive;
      Ready : out Boolean;
      Gone  : out Files.Types.String_Vectors.Vector)
   is
      Asked : Boolean;
   begin
      Sweeper.Take (Owner, The_Trash, Days, Gone, Ready, Asked);
      if not Asked then
         Sweeper.Request (Owner, The_Trash, Days);
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Sweeper.Release (Owner);
   end Release;

end Files.Application.Trash_Ageing;
