package body Files.Undo.History is

   function From_Paths (Action : Undo_Entry) return Files.Types.String_Vectors.Vector is
   begin
      return Paths : Files.Types.String_Vectors.Vector do
         for Item of Action.Items loop
            Paths.Append (Item.From);
         end loop;
      end return;
   end From_Paths;

   function Replaced_Trash (Action : Undo_Entry) return Files.Types.String_Vectors.Vector is
   begin
      return Paths : Files.Types.String_Vectors.Vector do
         for Original of Action.Replaced loop
            Paths.Append (Original.Trash);
         end loop;
      end return;
   end Replaced_Trash;

   function Held_Sequences (Undo, Redo : Undo_Entry_Vectors.Vector) return Sequence_Sets.Set is
      Result : Sequence_Sets.Set;
   begin
      for Action of Undo loop
         if Action.Sequence > 0 then
            Result.Include (Action.Sequence);
         end if;
      end loop;
      for Action of Redo loop
         if Action.Sequence > 0 then
            Result.Include (Action.Sequence);
         end if;
      end loop;
      return Result;
   end Held_Sequences;

   function Pruned_Left_Out
     (Left_Out : Sequence_Vectors.Vector;
      Held     : Sequence_Sets.Set;
      Next     : Positive) return Sequence_Vectors.Vector
   is
      Listed : Sequence_Sets.Set;
      Result : Sequence_Vectors.Vector;
   begin
      for Sequence of Left_Out loop
         if Sequence < Next and then not Held.Contains (Sequence) and then not Listed.Contains (Sequence) then
            Listed.Include (Sequence);
            Result.Append (Sequence);
         end if;
      end loop;
      return Result;
   end Pruned_Left_Out;

   function Pruned_Dropped
     (Dropped  : Sequence_Vectors.Vector;
      Left_Out : Sequence_Vectors.Vector;
      Held     : Sequence_Sets.Set;
      Next     : Positive) return Sequence_Vectors.Vector
   is
      Excluded : Sequence_Sets.Set := Held;
      Result   : Sequence_Vectors.Vector;
   begin
      for Sequence of Left_Out loop
         Excluded.Include (Sequence);
      end loop;
      for Sequence of Dropped loop
         if Sequence < Next and then not Excluded.Contains (Sequence) then
            Excluded.Include (Sequence);
            Result.Append (Sequence);
         end if;
      end loop;
      return Result;
   end Pruned_Dropped;

end Files.Undo.History;
