with Files.Diagnostics;
with Files.Items;
with Files.Jobs.Context;
with Files.Prompts;
with Hostkit.Directory_Listing;
with Hostkit.Fs;
separate (Files.Operations.Metadata)
function Set_Tree_Permissions
  (Model    : in out Files.Model.Window_Model;
   Mode     : Natural;
   Settings : Files.Settings.Settings_Model)
   return Operation_Result
is
   Failed_Key : constant String := "error.permissions.failed";
   Refusal    : constant Operation_Result := Creation_Refusal (Model, Failed_Key);
   Items      : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Outermost_Items (Model);
   Changed    : Files.Undo.History.Undo_Item_Vectors.Vector;
   --  The first that kept its permissions, and why.
   Problem, Problem_Path : Files.Types.UString;

   procedure Note_Problem (Key, Path : String) is
   begin
      if Length (Problem) = 0 then
         Problem := To_Unbounded_String (Key);
         Problem_Path := To_Unbounded_String (Path);
      end if;
   end Note_Problem;

   procedure Change (Path : String; Folder : Boolean) is
      Available : Boolean;
      Old_Mode  : Natural := Files.File_System.Permissions.Permission_Bits_Of (Path, Available);
      New_Mode  : constant Natural := Files.Prompts.Mode_In_Tree (Mode, Old_Mode, Folder);
      Old_Access, New_Access, Identity : Files.Types.UString;
   begin
      if not Available then
         Note_Problem (Failed_Key, Path);
      elsif New_Mode /= Old_Mode then
         declare
            Done : constant Files.File_System.Mutation_Result :=
              Files.File_System.Permissions.Change_Access
                (Path, "", New_Mode, "", Old_Mode, Old_Access, New_Access, Identity);
         begin
            if Done.Success then
               Changed.Append
                 (Files.Undo.History.Undo_Item'
                    (From          => To_Unbounded_String (Path),
                     To            =>
                       To_Unbounded_String (Files.Undo.Payloads.Mode_Text (Old_Mode, To_String (Old_Access))),
                     Forward       =>
                       To_Unbounded_String (Files.Undo.Payloads.Mode_Text (New_Mode, To_String (New_Access))),
                     Identity      => Identity,
                     Tree_Revision => Null_Unbounded_String));
            else
               Note_Problem (To_String (Done.Error_Key), Path);
            end if;
         end;
      end if;
   end Change;

   --  A folder's contents first: it may be closed to us afterwards.
   procedure Change_Tree (Path : String) is
   begin
      if Files.Jobs.Context.Cancelled or else Hostkit.Fs.Is_Link (Path) then
         return;
      end if;
      case Hostkit.Fs.Kind_Of (Path) is
         --  refusal-safe: one that is not seen keeps what it has, and that is said
         when Hostkit.Fs.Missing_Entry       => Note_Problem (Failed_Key, Path);
         when Hostkit.Fs.Special_File_Entry  => null;
         when Hostkit.Fs.Ordinary_File_Entry => Change (Path, Folder => False);
         when Hostkit.Fs.Directory_Entry     =>
            declare
               Entries : Hostkit.Directory_Listing.Entry_Vectors.Vector;
            begin
               if Hostkit.Directory_Listing.List (Path, Entries) then
                  for Found of Entries loop
                     if Found.Name not in "." | ".." then
                        Change_Tree (Hostkit.Fs.Join (Path, Found.Name));
                     end if;
                  end loop;
               else
                  Note_Problem (Failed_Key, Path);
               end if;
            end;
            if not Files.Jobs.Context.Cancelled then
               Change (Path, Folder => True);
            end if;
      end case;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Operations.Metadata.Set_Tree_Permissions");
         Note_Problem (Failed_Key, Path);
   end Change_Tree;
begin
   if Refusal.Status /= Operation_Success then
      return Refusal;
   elsif not Files.File_System.Permissions.Supports_Permissions then
      return Disabled (Model, "error.permissions.unsupported");
   end if;
   for Item of Items loop
      Change_Tree (To_String (Item.Full_Path));
   end loop;
   if Changed.Is_Empty and then Length (Problem) > 0 then
      return Failed (Model, To_String (Problem), To_String (Problem_Path));
   end if;
   declare
      Notice : constant String :=
        (if Changed.Is_Empty then ""
         else Undo_Notice (Record_Undo (Model, Files.Undo.History.Undo_Set_Permissions, Published (Changed))));
   begin
      if Length (Problem) > 0 then
         Reload_With_Error (Model, Settings, To_String (Problem), To_String (Problem_Path), Notice_Key => Notice);
         return Make_Result (Operation_Failed, To_String (Problem), To_String (Problem_Path));
      end if;
      return Reload_Saying (Model, Settings, Notice, Preserve_Selection => True);
   end;
end Set_Tree_Permissions;
