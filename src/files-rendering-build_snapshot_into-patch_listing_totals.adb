with Files.Model.Listing_Totals;
with Files.Text_Basics;
separate (Files.Rendering.Build_Snapshot_Into)
   --  Each folder row's full size read from the model (a lookup per folder),
   --  and the size of everything listed summed for the status bar: a file
   --  counts its own size, a folder what is known of it so far. The rows of
   --  a folder open in place are in that folder's size already.
   procedure Patch_Listing_Totals is
      use type Files.Types.Folder_Total_State;
      Sum     : Long_Long_Integer := 0;
      Pending : Boolean := False;
   begin
      for Row of Snapshot.Items loop
         if not Row.Is_Group_Header then
            if Snapshot.Show_Item_Totals and then Row.Kind = Files.Types.Directory_Item then
               declare
                  Found : constant Files.Model.Listing_Totals.Total :=
                    Files.Model.Listing_Totals.Total_Of (Model, Row.Full_Path);
               begin
                  Row.Total_State := Found.State;
                  Row.Total_Bytes := Found.Bytes;
                  if Row.Depth = 0 then
                     Sum := Files.Text_Basics.Saturating_Add (Sum, Found.Bytes);
                     Pending := Pending or else Found.State in Files.Types.Total_Waiting | Files.Types.Total_Counting;
                  end if;
               end;
            else
               Row.Total_State := Files.Types.Total_Not_Shown;
               Row.Total_Bytes := 0;
               if Row.Size_Available and then Row.Depth = 0 then
                  Sum := Files.Text_Basics.Saturating_Add (Sum, Row.Size);
               end if;
            end if;
         end if;
      end loop;
      Snapshot.Listing_Total_Bytes := Sum;
      Snapshot.Listing_Total_Pending := Pending;
      Snapshot.Rows_Totals_Shown := Snapshot.Show_Item_Totals;
      Snapshot.Rows_Totals_Revision := Files.Model.Listing_Totals.Revision (Model);
   end Patch_Listing_Totals;
