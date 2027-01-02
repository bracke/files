with Files.Extra_Info;
with Guikit.Shared_Bytes;
separate (Files_Suite.Recovery)
   --  Every field of a directory item survives the helper's transport: each
   --  is given its own value, unlike any default and unlike its neighbours of
   --  the same type, so two fields read back in each other's place, or one
   --  the record no longer writes, leaves the item read back unequal.
   procedure Test_Job_Item_Full_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Items.Directory_Item;
      use type Ada.Calendar.Time;
      Path    : constant String := Join (Root, "full-job-item");
      File    : Ada.Streams.Stream_IO.File_Type;
      Items   : Files.Items.Item_Vectors.Vector;
      Item    : Files.Items.Directory_Item;
      Pixels  : Guikit.Shared_Bytes.Byte_Vectors.Vector;
   begin
      Reset_Root;
      Item.Name := To_Unbounded_String ("every-field.txt");
      Item.Full_Path := To_Unbounded_String (Join (Root, "every-field.txt"));
      Item.Parent_Path := To_Unbounded_String (Root);
      Item.Hidden := True;
      Item.Kind := Files.Types.Executable_Item;
      Item.Filetype := To_Unbounded_String ("text/x-script");
      Item.Icon_Id := To_Unbounded_String ("icon-script");
      Item.Size_Available := True;
      Item.Size := 123_456_789_012;
      Item.Creation_Available := True;
      Item.Creation_Time := Ada.Calendar.Time_Of (2001, 2, 3, 4_000.0);
      Item.Modified_Available := True;
      Item.Modified_Time := Ada.Calendar.Time_Of (2005, 6, 7, 8_000.0);
      Item.Permissions := To_Unbounded_String ("rwxr-x---");
      Item.Mode_Available := True;
      Item.Mode_Bits := 8#750#;
      Item.Ownership_Available := True;
      Item.Owner_Id := 1_001;
      Item.Group_Id := 2_002;
      Item.Filetype_Extra :=
        (Of_Kind => Files.Extra_Info.Text_Lines,
         Count   => 42,
         Capped  => True,
         Subject => To_Unbounded_String ("source.ada"),
         Value   => To_Unbounded_String ("utf8"),
         Width   => 3,
         Height  => 5,
         Photo   =>
           (Camera => To_Unbounded_String ("Maker One"), Lens => To_Unbounded_String ("50mm"), Exposure => 4_000,
            Aperture => 280, Sensitivity => 400, Focal_Length => 500, Located => True,
            Latitude => -33_856_800, Longitude => 151_215_300));
      Item.Filetype_Extra_Loaded := True;
      Item.Thumbnail_Available := True;
      Item.Thumbnail_Path := To_Unbounded_String (Join (Root, "thumb.ppm"));
      Item.Thumbnail_Width := 2;
      Item.Thumbnail_Height := 1;
      for Index in 1 .. 8 loop
         Pixels.Append (Interfaces.Unsigned_8 (Index * 17));
      end loop;
      Item.Thumbnail_Pixels := Guikit.Shared_Bytes.To_Shared (Pixels);
      Item.Metadata_Error := True;
      Item.Error_Key := To_Unbounded_String ("error.metadata.read");
      Item.Found :=
        (Number => 412, On_Page => True, Unnumbered => True, Match => To_Unbounded_String ("Needle"),
         Around => To_Unbounded_String ("a Needle here"), Copies => 3, Group => 2);
      Items.Append (Item);
      Items.Append ((Item with delta Name => To_Unbounded_String ("second"), Hidden => False));

      Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Path);
      Files.Job_Payloads.Write_Items (Ada.Streams.Stream_IO.Stream (File), Items);
      Ada.Streams.Stream_IO.Close (File);
      Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
      declare
         Decoded : constant Files.Items.Item_Vectors.Vector :=
           Files.Job_Payloads.Read_Items (Ada.Streams.Stream_IO.Stream (File));
      begin
         Assert (Ada.Streams.Stream_IO.End_Of_File (File), "the record is read to its end, nothing left over");
         Ada.Streams.Stream_IO.Close (File);
         Files_Suite.Support.Assert_Equal (Natural (Decoded.Length), 2, "both items come back");
         Assert (Decoded (1) = Items (1), "the first item comes back equal in every field");
         Assert (Decoded (2) = Items (2), "the second item comes back equal in every field");
         Assert
           (Decoded (1).Creation_Time /= Decoded (1).Modified_Time
            and then Decoded (1).Thumbnail_Width /= Decoded (1).Thumbnail_Height
            and then Decoded (1).Filetype_Extra.Width /= Decoded (1).Filetype_Extra.Height,
            "same-typed neighbours keep their own values");
      end;
   exception
      when others =>
         if Ada.Streams.Stream_IO.Is_Open (File) then
            Ada.Streams.Stream_IO.Close (File);
         end if;
         raise;
   end Test_Job_Item_Full_Round_Trip;
