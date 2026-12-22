# Subset Sum Problem Using MIPS Assembly

## Overview
This project implements the **Subset Sum Problem** using MIPS Assembly language.

The program reads a target sum and a list of integers from an input file, then checks whether a non-empty subset of the given numbers adds up to the target value.

## Features
- Reads input from a text file.
- Supports positive and negative integers.
- Searches for a non-empty subset whose sum equals the target.
- Displays the result in the MARS console.
- Writes the result to an output text file.
- Handles invalid input and file errors.

## Technologies Used
- MIPS Assembly
- MARS MIPS Simulator

## Input Format
The input file should contain:
1. The target sum on the first line.
2. The list of integers on the second line.

Example:

```text
9
2 4 5 7
```

## Output
If a matching subset is found, the program displays the selected subset and its sum.

If no matching subset exists, the program reports:

```text
No Solution Exists
```

The result is also saved in `output.txt`.

## How to Run
1. Open `SubsetSumProject.asm` using the MARS simulator.
2. Assemble the program.
3. Run the program.
4. Enter the input file name or its full path when prompted.
5. Check the console and the generated `output.txt` file.

**Note:** Make sure MARS uses the project folder as its working directory so that `output.txt` is created in the expected location.

## Testing
The program was tested with different cases, including:
- No solution.
- Negative numbers.
- Target sum equal to zero.
- A single-element array.
- Duplicate numbers.
- Maximum array size (20 elements).
- Large positive and negative values.

## Project Information
**Course:** Computer Architecture

**Project:** Subset Sum Problem Using MIPS Assembly

**Simulator:** MARS
