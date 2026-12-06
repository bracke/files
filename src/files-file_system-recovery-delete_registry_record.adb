with Files.Name_Parts;
with Files.Text_Basics;

separate (Files.File_System.Recovery)
   procedure Delete_Registry_Record (Directory : String) is
      Root : constant String := Registry_Root (Create => False);
      Hold : Registry_Hold;
      Count : Natural;
      Only_Records : Boolean;
   begin
      if Root = ""
        or else Files.IO.Fs_Primitives.Parent_Directory (Directory) /= Root
        or else not Files.Text_Basics.Starts_With
                      (Files.Name_Parts.Leaf_Of (Directory), Files.Protocol_Names.Recovery_Stage_Prefix)
        or else Hostkit.Fs.Is_Link (Directory)
      then
         return;
      end if;
      Hold_Registry (Root, Hold);
      Survey_Slot (Directory, Count, Only_Records);
      --  A record and nothing else, or an empty slot a Register left.
      if Count <= 1 and then Only_Records then
         Delete_Owned_Tree (Directory);
      end if;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.File_System.Recovery");
   end Delete_Registry_Record;
