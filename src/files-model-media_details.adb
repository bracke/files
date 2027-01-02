with Files.Model.Support;

package body Files.Model.Media_Details is

   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Files.Types.Item_Kind;

   --  The most files asked for at once: a batch ends by time well before.
   Max_Batch : constant := 200;

   procedure Retarget (Model : in out Window_Model; Wanted : Boolean) is
      Kept : Media_Maps.Map;
      --  The listing changed: what is known is taken over file by file.
      Anew : constant Boolean := Model.Media_Rows_Revision /= Model.Rows_Revision_Value;
   begin
      if not Wanted then
         Model.Media_Batch.Clear;
         Model.Media_Settled := False;
         if not Model.Media_Known.Is_Empty then
            Model.Media_Known.Clear;
            Support.Note_Media_Details (Model);
         end if;
         return;
      elsif not Anew and then (Model.Media_Settled or else not Model.Media_Batch.Is_Empty) then
         return;
      end if;
      Model.Media_Batch.Clear;
      for Item of Model.Items loop
         if Item.Kind = Files.Types.Regular_File_Item
           and then Files.Media_Facts.Is_Media (To_String (Item.Filetype))
         then
            declare
               Known : constant Media_Maps.Cursor := Model.Media_Known.Find (Item.Full_Path);
            begin
               if Media_Maps.Has_Element (Known) and then Media_Maps.Element (Known).Listed = Item.Modified_Time then
                  if Anew then
                     Kept.Include (Item.Full_Path, Media_Maps.Element (Known));
                  end if;
               elsif Natural (Model.Media_Batch.Length) < Max_Batch then
                  Model.Media_Batch.Append
                    (Files.Media_Facts.Target'
                       (Path => Item.Full_Path, Filetype => Item.Filetype, Listed => Item.Modified_Time));
               end if;
            end;
         end if;
         exit when not Anew and then Natural (Model.Media_Batch.Length) >= Max_Batch;
      end loop;
      if Anew then
         Model.Media_Known := Kept;
      end if;
      Model.Media_Settled := Model.Media_Batch.Is_Empty;
      Model.Media_Rows_Revision := Model.Rows_Revision_Value;
   end Retarget;

   function Batch (Model : Window_Model) return Files.Media_Facts.Target_Vectors.Vector is (Model.Media_Batch);

   procedure Note (Model : in out Window_Model; Found : Files.Media_Facts.Answer_Vectors.Vector) is
   begin
      for File of Found loop
         Model.Media_Known.Include (File.Path, File);
      end loop;
      if Found.Is_Empty then
         --  The reader failed: not asked again until the listing changes.
         Model.Media_Settled := True;
      else
         Support.Note_Media_Details (Model);
         Resort_For_Media (Model);
      end if;
      Model.Media_Batch.Clear;
   end Note;

   function Facts_Of
     (Model : Window_Model;
      Path  : Ada.Strings.Unbounded.Unbounded_String)
      return Files.Media_Facts.Facts
   is
      Known : constant Media_Maps.Cursor := Model.Media_Known.Find (Path);
   begin
      return (if Media_Maps.Has_Element (Known) then Media_Maps.Element (Known).Found else (others => <>));
   end Facts_Of;

   function Revision (Model : Window_Model) return Natural is (Model.Media_Details_Revision);

end Files.Model.Media_Details;
