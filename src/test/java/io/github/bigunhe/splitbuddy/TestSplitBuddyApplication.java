package io.github.bigunhe.splitbuddy;

import org.springframework.boot.SpringApplication;

public class TestSplitBuddyApplication {

	public static void main(String[] args) {
		SpringApplication.from(SplitBuddyApplication::main).with(TestcontainersConfiguration.class).run(args);
	}

}
