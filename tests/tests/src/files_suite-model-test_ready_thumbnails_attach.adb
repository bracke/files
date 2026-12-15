with Files.Model.Thumbnails;
with Guikit.Shared_Bytes;

separate (Files_Suite.Model)
   --  Thumbnails made after the listing was shown are attached a few items
   --  at a time, carrying on where the last pass stopped, and only to the
   --  items that may have one and do not yet.
   procedure Test_Ready_Thumbnails_Attach (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Model : Files.Model.Window_Model;
      Items : Files.Items.Item_Vectors.Vector;
      Asked : Natural := 0;

      function Item (Name : String) return Files.Items.Directory_Item is
         Result : Files.Items.Directory_Item;
      begin
         Result.Name := To_Unbounded_String (Name);
         Result.Full_Path := To_Unbounded_String ("/pictures/" & Name);
         Result.Kind := Files.Types.Regular_File_Item;
         return Result;
      end Item;

      --  Only the images may have a thumbnail.
      function Wants (Each : Files.Items.Directory_Item) return Boolean is
        (Ada.Strings.Fixed.Index (To_String (Each.Name), ".png") > 0);

      --  Every image's thumbnail is ready.
      procedure Read (Each : in out Files.Items.Directory_Item; Found : out Boolean) is
      begin
         Asked := Asked + 1;
         Found := True;
         Each.Thumbnail_Available := True;
         Each.Thumbnail_Path := To_Unbounded_String ("/cache/" & To_String (Each.Name));
         Each.Thumbnail_Width := 2;
         Each.Thumbnail_Height := 2;
         Each.Thumbnail_Pixels := Guikit.Shared_Bytes.Empty;
      end Read;

      function Thumbnailed return Natural is
         Count : Natural := 0;
      begin
         for Index in 1 .. Files.Model.Visible_Count (Model) loop
            if Files.Model.Visible_Item (Model, Index).Thumbnail_Available then
               Count := Count + 1;
            end if;
         end loop;
         return Count;
      end Thumbnailed;

      Attached : Natural;
      Before   : Natural;
   begin
      Items.Append (Item ("a.png"));
      Items.Append (Item ("b.txt"));
      Items.Append (Item ("c.png"));
      Items.Append (Item ("d.png"));
      Files.Model.Initialize (Model, "/pictures", Items, "/home");

      Before := Files.Model.Revision (Model);
      Files.Model.Thumbnails.Attach_Ready (Model, Wants'Access, Read'Access, Limit => 2, Attached => Attached);
      Assert (Attached = 2 and then Asked = 2, "a pass asks about at most Limit images");
      Assert (Thumbnailed = 2, "the two thumbnails read are shown");
      Assert (Files.Model.Revision (Model) /= Before, "attaching a thumbnail redraws the view");

      Files.Model.Thumbnails.Attach_Ready (Model, Wants'Access, Read'Access, Limit => 2, Attached => Attached);
      Assert (Attached = 1 and then Asked = 3, "the next pass carries on with the image left, and skips the text file");
      Assert (Thumbnailed = 3, "every image now has its thumbnail");

      Before := Files.Model.Revision (Model);
      Files.Model.Thumbnails.Attach_Ready (Model, Wants'Access, Read'Access, Limit => 2, Attached => Attached);
      Assert (Attached = 0 and then Asked = 3, "items that have a thumbnail are not asked about again");
      Assert (Files.Model.Revision (Model) = Before, "a pass that attaches nothing does not redraw");
   end Test_Ready_Thumbnails_Attach;
