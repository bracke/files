separate (Files.File_System.Search)
function Is_Leftover (Item : Directory_Item; Kind : Files.Filter_Terms.Leftover_Kind) return Boolean is
   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;

   Path : constant String := To_String (Item.Full_Path);

   --  Links that lead to links are followed this far, as a host does.
   Max_Links : constant := 40;

   function Holds_Nothing return Boolean is
      Empty : Boolean := True;

      procedure See (Name : String; Stop : in out Boolean) is
         pragma Unreferenced (Name);
      begin
         Empty := False;
         Stop := True;
      end See;
   begin
      Files.IO.Fs_Primitives.For_Each_Name (Path, See'Access);
      return Empty;
   end Holds_Nothing;

   --  Whether the links from Path on end at a name the host says is not
   --  there; also when they lead round in a circle.
   function Leads_Nowhere return Boolean is
      Place  : UString := Item.Full_Path;
      Target : UString;
   begin
      --  refusal-safe: one the host will not answer for is looked at link by
      --  link below, and is broken only where a name is gone for sure.
      if Files.IO.Fs_Primitives.Exists (Path) then
         return False;
      end if;
      for Step in 1 .. Max_Links loop
         if not Hostkit.Fs.Read_Link_Target (To_String (Place), Target) then
            --  An entry that is no link, and which the host would not show.
            return False;
         end if;
         Place :=
           (if Files.Path_Checks.Valid_Absolute_Path (Target) then Target
            else To_Unbounded_String
                   (Hostkit.Fs.Join
                      (Files.IO.Fs_Primitives.Parent_Directory (To_String (Place)), To_String (Target))));
         if Files.IO.Fs_Primitives.Entry_Is_Absent (To_String (Place)) then
            return True;
         end if;
      end loop;
      return True;
   end Leads_Nowhere;
begin
   return
     (case Kind is
         when Files.Filter_Terms.No_Leftover  => True,
         when Files.Filter_Terms.Empty_Folder => Item.Kind = Files.Types.Directory_Item and then Holds_Nothing,
         when Files.Filter_Terms.Broken_Link  => Item.Kind = Files.Types.Symlink_Item and then Leads_Nowhere);
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
      return False;
end Is_Leftover;
