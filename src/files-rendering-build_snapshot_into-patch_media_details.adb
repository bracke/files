with Files.Media_Facts;
separate (Files.Rendering.Build_Snapshot_Into)
   --  Each picture's, sound's and film's row takes what is known of it for
   --  the media columns (a lookup per such row).
   procedure Patch_Media_Details is
   begin
      for Row of Snapshot.Items loop
         if not Row.Is_Group_Header and then Files.Media_Facts.Is_Media (To_String (Row.Filetype)) then
            Row.Media := Files.Model.Media_Details.Facts_Of (Model, Row.Full_Path);
         end if;
      end loop;
      Snapshot.Rows_Media_Revision := Files.Model.Media_Details.Revision (Model);
   end Patch_Media_Details;
