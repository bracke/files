with Files.Timing;
separate (Files.File_System.Trash)
function Delete_Older_Than (Days : Positive) return Files.Types.String_Vectors.Vector is
   Backend : constant Trash_Backend := Trash_Backend_Of_Current_Environment;
   Now     : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   Stay    : constant Duration := Duration (Days) * 86_400.0;
   Result  : Files.Types.String_Vectors.Vector;

   procedure Sweep (Base : String) is
      Info_Dir  : constant String := Trash_Info_Directory (Base);
      Items_Dir : constant String := Trash_Items_Directory (Base);

      procedure Check (Leaf : String; Stop : in out Boolean) is
         pragma Unreferenced (Stop);
         Trashed : Ada.Calendar.Time;
      begin
         if Leaf'Length > Trash_Info_Suffix'Length
           and then Leaf (Leaf'Last - Trash_Info_Suffix'Length + 1 .. Leaf'Last) = Trash_Info_Suffix
           and then Deleted_At (Hostkit.Fs.Join (Info_Dir, Leaf), Trashed)
           and then Files.Timing.Elapsed (Now, Trashed, Stay)
         then
            declare
               Item : constant String :=
                 Hostkit.Fs.Join (Items_Dir, Leaf (Leaf'First .. Leaf'Last - Trash_Info_Suffix'Length));
            begin
               --  refusal-safe: what cannot be looked at stays.
               if Files.IO.Fs_Primitives.Entry_Exists (Item) and then Delete_Trashed_Item (Item).Success then
                  Result.Append (To_Unbounded_String (Item));
                  Files.Diagnostics.Trace ("Files.File_System", "old_trash_removed=" & Item);
               end if;
            end;
         end if;
      exception
         when Swallowed : others =>
            --  One that cannot be judged or removed stays; the rest go on.
            Files.Diagnostics.Note (Swallowed, "Files.File_System");
      end Check;
   begin
      if Files.IO.Fs_Primitives.Directory_Exists (Info_Dir) then
         Files.IO.Fs_Primitives.For_Each_Name (Info_Dir, Check'Access);
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
   end Sweep;
begin
   if Backend in Trash_Xdg_Data_Home | Trash_Home_Data then
      declare
         Home : constant String := Trash_Base_Path;
      begin
         if Home /= "" then
            Sweep (Home);
         end if;
      end;
      for Base of Volume_Trash_Bases loop
         Sweep (To_String (Base));
      end loop;
   end if;
   return Result;
end Delete_Older_Than;
