with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;
with Files.File_System.Folder_Comparison;

package body Files.Application.Folder_Reader is
   use Ada.Strings.Unbounded;
   use Files.Folder_Differences;

   function Compare (Path : String; Right : Unbounded_String) return Comparison is
     (Files.File_System.Folder_Comparison.Compared (Path, To_String (Right)));

   function Unread return Comparison is (others => <>);

   function Always (Value : Comparison) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Slots is new Files.Application.Background_Slots
     (Parameters  => Unbounded_String,
      Result      => Comparison,
      Work        => Compare,
      Failed      => Unread,
      Handed_Once => Always);

   procedure Poll
     (Owner : Window_Key;
      Left  : String;
      Right : String;
      Found : out Comparison;
      Ready : out Boolean)
   is
      Asked : Boolean;
   begin
      Slots.Take (Owner, Left, To_Unbounded_String (Right), Found, Ready, Asked);
      if not Asked then
         Slots.Request (Owner, Left, To_Unbounded_String (Right));
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Slots.Release (Owner);
   end Release;

end Files.Application.Folder_Reader;
