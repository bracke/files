with Ada.Calendar;
with Ada.Containers;
with Ada.Containers.Vectors;

with Hostkit.Fs;

with Files.Text_Case;

package body Files.Item_Lists is

   use Ada.Strings.Unbounded;
   use type Files.Types.Sort_Field;
   use type Ada.Calendar.Time;

   subtype Directory_Item is Files.Items.Directory_Item;
   package Item_Vectors renames Files.Items.Item_Vectors;

   --  The built-in type and icon tables Make_Item reads, built once when the
   --  program starts and only read after: building them per item cost a
   --  hundred map inserts for each row a snapshot rebuild asked about.
   Default_Classes : constant Files.File_Types.Classification := Files.File_Types.Default_Classification;

   --  The one item maker both Make_Items use: Type_Name as given, or
   --  worked out by Classes when "".
   function Classified_Item
     (Parent_Path : String;
      Name        : String;
      Kind        : Files.Types.Item_Kind;
      Filetype    : String;
      Classes     : Files.File_Types.Classification)
      return Directory_Item
   is
      Type_Name : constant String :=
        (if Filetype /= "" then Filetype else Files.File_Types.Detect_Filetype (Classes, Kind, Name));
      --  Hostkit.Fs.Join only joins the text.
      Full      : constant String := Hostkit.Fs.Join (Parent_Path, Name);
   begin
      return
        (Name        => To_Unbounded_String (Name),
         Full_Path   => To_Unbounded_String (Full),
         Parent_Path => To_Unbounded_String (Parent_Path),
         Hidden      => Name'Length > 0 and then Name (Name'First) = '.',
         Kind        => Kind,
         Filetype    => To_Unbounded_String (Type_Name),
         Icon_Id     => To_Unbounded_String (Files.File_Types.Icon_Id_For (Classes, Kind, Type_Name)),
         others      => <>);
   end Classified_Item;

   function Make_Item
     (Parent_Path : String;
      Name        : String;
      Kind        : Files.Types.Item_Kind;
      Filetype    : String := "")
      return Directory_Item is (Classified_Item (Parent_Path, Name, Kind, Filetype, Default_Classes));

   function Make_Item
     (Parent_Path : String;
      Name        : String;
      Kind        : Files.Types.Item_Kind;
      Classes     : Files.File_Types.Classification)
      return Directory_Item is (Classified_Item (Parent_Path, Name, Kind, "", Classes));

   procedure Sort_Items
     (Items        : in out Item_Vectors.Vector;
      Field        : Files.Types.Sort_Field;
      Ascending    : Boolean;
      Folder_Bytes : access function
        (Path : Ada.Strings.Unbounded.Unbounded_String; Bytes : out Long_Long_Integer) return Boolean := null;
      Facts_Of     : access function
        (Path : Ada.Strings.Unbounded.Unbounded_String) return Files.Media_Facts.Facts := null)
   is
      Count : constant Natural := Natural (Items.Length);
   begin
      if Count <= 1 then
         return;
      end if;

      declare
         --  Decorate-sort: a case-insensitive comparison would recompute the
         --  fold key on both names for every one of the sort's O(N log N)
         --  comparisons. Here each item's accent-folded key is built once
         --  (N times), the sort reorders a cheap index permutation reading those
         --  keys, and the items are moved into place a single time at the end.
         type Sort_Key is record
            Name_Lower     : Unbounded_String;
            Filetype_Lower : Unbounded_String;
            --  The number sorted by: the item's own size or a folder's full
            --  size, a length or a picture's pixels; Sized when it is known.
            Sized          : Boolean := False;
            Size           : Long_Long_Integer := 0;
            --  The artist sorted by.
            Artist_Lower   : Unbounded_String;
            Taken          : Ada.Calendar.Time := Files.Types.Unknown_Time;
         end record;

         package Key_Vectors is new Ada.Containers.Vectors
           (Index_Type => Positive, Element_Type => Sort_Key);
         package Index_Vectors is new Ada.Containers.Vectors
           (Index_Type => Positive, Element_Type => Positive);

         --  Name_Lower is always needed -- it is the final tie-break for every
         --  field; Filetype_Lower only when sorting by filetype.
         Keys  : Key_Vectors.Vector;
         Order : Index_Vectors.Vector;

         function Name_Less (Left, Right : Positive) return Boolean is
         begin
            if Keys (Left).Name_Lower /= Keys (Right).Name_Lower then
               return Keys (Left).Name_Lower < Keys (Right).Name_Lower;
            elsif Items (Left).Name /= Items (Right).Name then
               return Items (Left).Name < Items (Right).Name;
            --  One name in several folders (search results): by path, and the
            --  listing's own order last, so the order never depends on the sort.
            elsif Items (Left).Full_Path /= Items (Right).Full_Path then
               return Items (Left).Full_Path < Items (Right).Full_Path;
            else
               return Left < Right;
            end if;
         end Name_Less;

         function Text_Less (Left, Right : Positive) return Boolean is
         begin
            if Keys (Left).Filetype_Lower /= Keys (Right).Filetype_Lower then
               return Keys (Left).Filetype_Lower < Keys (Right).Filetype_Lower;
            else
               return Items (Left).Filetype < Items (Right).Filetype;
            end if;
         end Text_Less;

         function Less (Left, Right : Positive) return Boolean is
            Forward_Order : Boolean := False;
            Reverse_Order : Boolean := False;
         begin
            case Field is
               when Files.Types.Sort_Name =>
                  Forward_Order := Name_Less (Left => Left, Right => Right);
                  Reverse_Order := Name_Less (Left => Right, Right => Left);
               when Files.Types.Sort_Type =>
                  Forward_Order := Text_Less (Left => Left, Right => Right);
                  Reverse_Order := Text_Less (Left => Right, Right => Left);
               when Files.Types.Sort_Kind =>
                  --  Folders apart from files; within a group, by name below.
                  declare
                     use type Files.Types.Item_Kind;
                     Left_Folder  : constant Boolean := Items (Left).Kind = Files.Types.Directory_Item;
                     Right_Folder : constant Boolean := Items (Right).Kind = Files.Types.Directory_Item;
                  begin
                     Forward_Order := Left_Folder and then not Right_Folder;
                     Reverse_Order := Right_Folder and then not Left_Folder;
                  end;
               when Files.Types.Sort_Size | Files.Types.Sort_Length | Files.Types.Sort_Dimensions =>
                  if Keys (Left).Sized /= Keys (Right).Sized then
                     return Keys (Left).Sized;
                  elsif Keys (Left).Size /= Keys (Right).Size then
                     Forward_Order := Keys (Left).Size < Keys (Right).Size;
                     Reverse_Order := Keys (Right).Size < Keys (Left).Size;
                  end if;
               when Files.Types.Sort_Artist =>
                  if Keys (Left).Sized /= Keys (Right).Sized then
                     return Keys (Left).Sized;
                  elsif Keys (Left).Artist_Lower /= Keys (Right).Artist_Lower then
                     Forward_Order := Keys (Left).Artist_Lower < Keys (Right).Artist_Lower;
                     Reverse_Order := not Forward_Order;
                  end if;
               when Files.Types.Sort_Taken =>
                  if Keys (Left).Sized /= Keys (Right).Sized then
                     return Keys (Left).Sized;
                  elsif Keys (Left).Taken /= Keys (Right).Taken then
                     Forward_Order := Keys (Left).Taken < Keys (Right).Taken;
                     Reverse_Order := not Forward_Order;
                  end if;
               when Files.Types.Sort_Created =>
                  if Items (Left).Creation_Available /= Items (Right).Creation_Available then
                     return Items (Left).Creation_Available;
                  elsif Items (Left).Creation_Time /= Items (Right).Creation_Time then
                     Forward_Order := Items (Left).Creation_Time < Items (Right).Creation_Time;
                     Reverse_Order := Items (Right).Creation_Time < Items (Left).Creation_Time;
                  end if;
               when Files.Types.Sort_Changed =>
                  if Items (Left).Modified_Available /= Items (Right).Modified_Available then
                     return Items (Left).Modified_Available;
                  elsif Items (Left).Modified_Time /= Items (Right).Modified_Time then
                     Forward_Order := Items (Left).Modified_Time < Items (Right).Modified_Time;
                     Reverse_Order := Items (Right).Modified_Time < Items (Left).Modified_Time;
                  end if;
            end case;

            if Field /= Files.Types.Sort_Name
              and then not Forward_Order
              and then not Reverse_Order
            then
               return Name_Less (Left, Right);
            elsif Ascending then
               return Forward_Order;
            else
               return Reverse_Order;
            end if;
         end Less;

         package Sorting is new Index_Vectors.Generic_Sorting ("<" => Less);

         Sorted : Item_Vectors.Vector;
      begin
         Keys.Reserve_Capacity (Ada.Containers.Count_Type (Count));
         Order.Reserve_Capacity (Ada.Containers.Count_Type (Count));
         for Index in 1 .. Count loop
            declare
               Key : Sort_Key;
            begin
               Key.Name_Lower :=
                 To_Unbounded_String (Files.Text_Case.Fold_For_Sort (To_String (Items (Index).Name)));
               if Field = Files.Types.Sort_Type then
                  Key.Filetype_Lower :=
                    To_Unbounded_String
                      (Files.Text_Case.Fold_For_Sort (To_String (Items (Index).Filetype)));
               end if;
               if Field = Files.Types.Sort_Size then
                  declare
                     use type Files.Types.Item_Kind;
                  begin
                     Key.Sized := Items (Index).Size_Available;
                     Key.Size  := Items (Index).Size;
                     if Folder_Bytes /= null and then Items (Index).Kind = Files.Types.Directory_Item then
                        Key.Sized := Folder_Bytes (Items (Index).Full_Path, Key.Size);
                     end if;
                  end;
               end if;
               if Field in Files.Types.Media_Sort_Field and then Facts_Of /= null then
                  declare
                     Facts : constant Files.Media_Facts.Facts := Facts_Of (Items (Index).Full_Path);
                  begin
                     case Files.Types.Media_Sort_Field (Field) is
                        when Files.Types.Sort_Length =>
                           Key.Size := Long_Long_Integer (Facts.Milliseconds);
                        when Files.Types.Sort_Artist =>
                           Key.Artist_Lower :=
                             To_Unbounded_String (Files.Text_Case.Fold_For_Sort (To_String (Facts.Artist)));
                        when Files.Types.Sort_Dimensions =>
                           Key.Size := Long_Long_Integer (Facts.Width) * Long_Long_Integer (Facts.Height);
                        when Files.Types.Sort_Taken =>
                           Key.Taken := Facts.Taken;
                     end case;
                     Key.Sized :=
                       Key.Size > 0 or else Length (Key.Artist_Lower) > 0
                       or else (Field = Files.Types.Sort_Taken and then Files.Media_Facts.Has_Date (Facts));
                  end;
               end if;
               Keys.Append (Key);
            end;
            Order.Append (Index);
         end loop;

         --  Generic_Sorting is not stable (GNAT's is a heapsort): Less is a total
         --  order, ending in the listing's own order, so no two items compare
         --  equal.
         Sorting.Sort (Order);

         --  Already in order (a listing the helper sorted the same way): keep
         --  the items where they are instead of copying every one.
         if (for all Position in Order.First_Index .. Order.Last_Index => Order (Position) = Position) then
            return;
         end if;
         Sorted.Reserve_Capacity (Ada.Containers.Count_Type (Count));
         for Index of Order loop
            Sorted.Append (Items (Index));
         end loop;

         Item_Vectors.Move (Target => Items, Source => Sorted);
      end;
   end Sort_Items;

end Files.Item_Lists;
