with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;
with Files.IO.Errors;

package body Files.Application.Tree_Reader is
   use Ada.Strings.Unbounded;
   use type Files.Types.Listing_Options;
   use type Files.Types.Sort_Field;

   --  What a read depends on besides the path.
   type Read_Policy is record
      Classes : Files.File_Types.Classification;
      Options : Files.Types.Listing_Options;
   end record;

   --  The maps are compared only for a sort by type, the one read they
   --  change (Load_Subdirectories classifies folders for nothing else):
   --  this runs inside the slots' protected object on every poll.
   function Same (Left, Right : Read_Policy) return Boolean is
     (Left.Options = Right.Options
      and then (Left.Options.Sort_Field /= Files.Types.Sort_Type
                or else Files.File_Types."=" (Left.Classes, Right.Classes)));

   function Read (Path : String; Policy : Read_Policy) return Files.File_System.Directory_Load_Result is
     (Files.File_System.Load_Subdirectories (Path, Policy.Classes, Policy.Options));

   function Unread return Files.File_System.Directory_Load_Result is
     ((Success   => False,
       Error_Key => To_Unbounded_String (Files.IO.Errors.Directory_Load_Key),
       others    => <>));

   --  A read, a failed one included, is handed out once: the node stops
   --  loading either way, and the next expand asks again.
   function Always (Load : Files.File_System.Directory_Load_Result) return Boolean is
      pragma Unreferenced (Load);
   begin
      return True;
   end Always;

   package Reader is new Files.Application.Background_Slots
     (Parameters  => Read_Policy,
      Result      => Files.File_System.Directory_Load_Result,
      Work        => Read,
      Failed      => Unread,
      Handed_Once => Always,
      "="         => Same);

   procedure Request
     (Owner   : Window_Key;
      Path    : String;
      Classes : Files.File_Types.Classification;
      Options : Files.Types.Listing_Options) is
   begin
      Reader.Request (Owner, Path, (Classes => Classes, Options => Options));
   end Request;

   procedure Take
     (Owner   : Window_Key;
      Path    : String;
      Classes : Files.File_Types.Classification;
      Options : Files.Types.Listing_Options;
      Load    : out Files.File_System.Directory_Load_Result;
      Ready   : out Boolean;
      Asked   : out Boolean) is
   begin
      Reader.Take (Owner, Path, (Classes => Classes, Options => Options), Load, Ready, Asked);
   end Take;

   procedure Release (Owner : Window_Key) is
   begin
      Reader.Release (Owner);
   end Release;

end Files.Application.Tree_Reader;
