import csv

def main():
    correct = 0
    total = 0

    with open("recommend_eval_results.csv", "r", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            v = (row.get("manual_correct") or "").strip()
            if v in ("0", "1"):
                total += 1
                correct += int(v)

    if total == 0:
        print("No manual labels found. Fill manual_correct with 0/1 first.")
        return

    print(f"Accuracy: {correct/total:.3f} ({correct}/{total})")

if __name__ == "__main__":
    main()