import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsOptional,
  IsString,
  Matches,
} from 'class-validator';
import { INTEREST_TOPICS, MIN_INTEREST_TOPICS } from '@shuk/shared';

const SLUG_PATTERN = /^[a-z0-9_]{2,32}$/;

export class UpdatePreferencesDto {
  @ApiProperty({
    type: [String],
    example: ['technology', 'gaming', 'music'],
    description: `Interest topic slugs from GET /preferences/topics. At least ${MIN_INTEREST_TOPICS} are required.`,
  })
  @IsArray()
  @ArrayMinSize(MIN_INTEREST_TOPICS)
  @ArrayMaxSize(INTEREST_TOPICS.length)
  @IsString({ each: true })
  @Matches(SLUG_PATTERN, { each: true })
  topics!: string[];

  @ApiPropertyOptional({
    description:
      'False while onboarding is still in flight, so the client is not told ' +
      'to skip the step before it has actually been completed.',
  })
  @IsOptional()
  @IsBoolean()
  completeOnboarding?: boolean;
}
