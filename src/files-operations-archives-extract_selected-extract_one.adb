with Files.File_System;
with Files.Operations.Archives.Extraction;
with Files.Operations.Archives.Tars;
with Files.Items;
separate (Files.Operations.Archives.Extract_Selected)
procedure Extract_One
  (Item   : Files.Items.Directory_Item;
   Stop   : out Boolean;
   Result : out Operation_Result)
is
   Item_Name : constant String := To_String (Item.Name);
   Full_Path : constant String := To_String (Item.Full_Path);
   --  Beside the archive, wherever the listing came from (a search
   --  or Recent lists items from other folders).
   Destination : constant String := Files.IO.Fs_Primitives.Parent_Directory (Full_Path);
begin
   Stop := False;
   if Destination = "" then
      Stop := True;
      Result := Failed;
      return;
   end if;
   if not Files.File_Types.Is_Extractable_Archive (Item_Name) then
      return;
   end if;
   declare
      Is_Tar : constant Boolean := Files.Operations.Archives.Tars.Is_Compressed_Or_Tar (Item_Name);
      Raw_Base : constant String :=
        (if Is_Tar then Files.Operations.Archives.Tars.Content_Name (Item_Name)
         else Files.Name_Parts.Stem_Of (Item_Name));
      Base     : constant String := (if Raw_Base = "" then "archive" else Raw_Base);

      --  A directory-unique destination folder name, e.g. "report"
      --  or "report (1)" when the first choice already exists.
      --  The bare name first, then "name (1)", "name (2)" and so on.
      function Unique_Name return String is
        (Files.File_System.First_Free_Leaf
           (Destination, Base, "", Files.Leaf_Names.Numbered_Marker'Access, First => 0));

      Dest_Name : constant String := Unique_Name;
      Dest_Dir  : constant String := Hostkit.Fs.Join (Destination, Dest_Name);
      Status    : Zlib.Status_Code;
      Stage     : constant String := Files.Jobs.Context.Create_Stage (Destination);
      Payload   : constant String := Hostkit.Fs.Join (Stage, Files.Protocol_Names.Stage_Payload);
      --  What identifies the published folder, for its Undo.
      Made_Identity, Made_Revision : Unbounded_String;

      --  Whether the job is cancelled, asked while zlib extracts this archive.
      function Stop_Asked return Boolean is (Archive_Work_Cancelled (Full_Path, Working));

      --  What a failure to read the archive with the password given means:
      --  the wrong one makes the data seem damaged, which an archive that
      --  cannot be extracted without one then is not.
      function Judged (Failure : Zlib.Status_Code) return Zlib.Status_Code is
         Trial   : constant String := Hostkit.Fs.Join (Stage, "trial");
         Without : Zlib.Status_Code;
      begin
         if Password = "" or else Is_Tar
           or else Failure not in Zlib.Invalid_Header | Zlib.Invalid_Checksum | Zlib.Invalid_Block_Type
             | Zlib.Invalid_Stored_Block | Zlib.Invalid_Huffman_Code | Zlib.Invalid_Distance
             | Zlib.Unexpected_End_Of_Input | Zlib.Unsupported_Method
         then
            return Failure;
         end if;
         Files.IO.Fs_Primitives.Create_Directory (Trial);
         Zlib.Extract_Archive_File_To_Directory (Full_Path, Trial, "", Cancel => Stop_Asked'Access, Status => Without);
         return (if Without = Zlib.Password_Required then Zlib.Invalid_Password else Failure);
      end Judged;
   begin
      declare
         Catalog_Status : Zlib.Status_Code;
         Entries : constant Zlib.Archive_Entry_Array :=
           (if Is_Tar then Files.Operations.Archives.Tars.List (Full_Path, Catalog_Status)
            else Zlib.List_Archive_File_Entries (Full_Path, Password, Catalog_Status));
         Capacity : constant Hostkit.Metadata.Volume_Capacity :=
           Hostkit.Metadata.Volume_Capacity_Of (Destination);
      begin
         --  A name it cannot extract is named: which entry, not
         --  only that the archive failed.
         if Catalog_Status = Zlib.Ok then
            declare
               Refused : constant String :=
                 Files.Operations.Archives.Extraction.First_Unextractable_At (Entries, Destination);
            begin
               if Refused /= "" then
                  Discard_Stage (Stage);
                  Finish_Failed_Undo (Model, Progress);
                  --  Archives extracted before this one are shown.
                  if Progress.Items.Is_Empty then
                     Files.Model.Set_Error (Model, Refused_Key, Refused);
                  else
                     Reload_With_Error (Model, Settings, Refused_Key, Refused);
                  end if;
                  Stop := True;
                  Result := Make_Result (Operation_Failed, Refused_Key, Directory);
                  return;
               end if;
            end;
         end if;
         if Catalog_Status /= Zlib.Ok then
            Catalog_Status := Judged (Catalog_Status);
            Discard_Stage (Stage);
            Stop := True;
            Result := Failed (Full_Path, Catalog_Status);
            return;
         elsif not Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
             (Entries,
              Free_Bytes        => Capacity.Free_Bytes,
              Free_Bytes_Known  => Capacity.Available,
              Free_Inodes       => Capacity.Free_Inode_Count,
              Free_Inodes_Known => Capacity.Inodes_Known)
         then
            --  The stage was made before the archive was read.
            Discard_Stage (Stage);
            Stop := True;
            Result := Failed;
            return;
         end if;
      end;
      Files.IO.Fs_Primitives.Create_Directory (Payload);
      --  The job's cancel is asked between members and while one streams,
      --  so a cancel stops a long extraction rather than waiting it out.
      if Is_Tar then
         declare
            Left_Out : Natural;
         begin
            Files.Operations.Archives.Tars.Extract (Full_Path, Payload, Left_Out, Status);
            Entries_Left_Out := Entries_Left_Out or else Left_Out > 0;
         end;
      else
         Zlib.Extract_Archive_File_To_Directory
           (Full_Path, Payload, Password, Cancel => Stop_Asked'Access, Status => Status);
      end if;

      if Status /= Zlib.Ok then
         Status := Judged (Status);
         Discard_Stage (Stage);
         Stop := True;
         Result := Failed (Full_Path, Status);
         return;
      elsif Archive_Work_Cancelled (Full_Path, Publishing)
        or else not Publish_Staged (Payload, Dest_Dir, Made_Identity, Made_Revision)
      then
         Discard_Stage (Stage);
         Stop := True;
         Result := Failed;
         return;
      end if;
      Discard_Stage (Stage);
      Append_Created
        (Model, Progress,
         (From          => To_Unbounded_String (Dest_Dir),
          Identity      => Made_Identity,
          Tree_Revision => Made_Revision,
          others        => <>));
      if not Extracted_Any then
         First_Created := To_Unbounded_String (Dest_Dir);
         Extracted_Any := True;
      end if;
   exception
      when others =>
         Discard_Stage (Stage);
         raise;
   end;
end Extract_One;
